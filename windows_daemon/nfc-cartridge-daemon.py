#!/usr/bin/env python3
"""
NFC Cartridge Reader Daemon (Serial) - Windows
==============================================
Monitors a serial-connected NFC reader on any Arduino-compatible
microcontroller. When the button is pressed, the MCU reads the NFC tag and
sends the command as a single line over serial. This daemon executes it.

Safety: the daemon performs a handshake before executing any line.
It sends "cartridge" and only proceeds if the device replies with "yes".
"""

import logging
import os
import subprocess
import sys
import time

try:
    import serial
    from serial.tools import list_ports
except ImportError:
    print("Missing dependency: pyserial. Install with: pip install pyserial", file=sys.stderr)
    sys.exit(1)

# ─── CONFIGURATION ──────────────────────────────────────────
# Optional: force a specific port instead of auto-detecting (e.g. COM7).
# Leave empty for auto-detect across all available serial ports.
SERIAL_PORT = os.environ.get("CARTRIDGE_SERIAL_PORT", "").strip()

BAUD_RATE = 115200
RETRY_INTERVAL = 3
HANDSHAKE_PASSCODE = "cartridge"
HANDSHAKE_REPLY = "yes"
HANDSHAKE_TIMEOUT = 1.5  # seconds per attempt (keep short when scanning ports)
HANDSHAKE_ATTEMPTS = 2
# ────────────────────────────────────────────────────────────

LOG_FILE = os.path.join(os.environ.get("TEMP", "."), "nfc-cartridge.log")


def setup_logging():
    logging.basicConfig(
        filename=LOG_FILE,
        level=logging.INFO,
        format="%(asctime)s [%(levelname)s] %(message)s",
        datefmt="%H:%M:%S",
    )
    con = logging.StreamHandler()
    con.setLevel(logging.INFO)
    con.setFormatter(logging.Formatter("%(asctime)s [%(levelname)s] %(message)s", datefmt="%H:%M:%S"))
    logging.getLogger("").addHandler(con)


def candidate_ports():
    """Return serial port names to try, in order (any microcontroller)."""
    if SERIAL_PORT:
        return [SERIAL_PORT]

    ports = []
    try:
        for port in list_ports.comports():
            if port.device:
                ports.append(port.device)
    except Exception as e:
        logging.warning("Could not enumerate serial ports: %s", e)

    # Prefer USB serial ports first; still try everything else as a fallback.
    def priority(dev):
        name = dev.lower()
        if "usb" in name or "com" in name:
            return 0
        return 1

    return sorted(set(ports), key=priority)


def execute_command(command):
    command = command.strip()
    if not command:
        return
    logging.info("Executing: %s", command)
    # Run via cmd.exe so typical Windows commands work as written on the tag.
    # CREATE_NO_WINDOW avoids flashing a console for each command.
    creationflags = 0
    startupinfo = None
    if os.name == "nt":
        creationflags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
        startupinfo = subprocess.STARTUPINFO()
        startupinfo.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    subprocess.Popen(
        ["cmd.exe", "/c", command],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        creationflags=creationflags,
        startupinfo=startupinfo,
    )


def handshake(ser):
    """
    Confirm the connected device is our cartridge reader.
    Protocol: send 'cartridge\\n' and expect a line 'yes'.
    Returns True on success, False otherwise.
    """
    for attempt in range(1, HANDSHAKE_ATTEMPTS + 1):
        try:
            ser.reset_input_buffer()
            ser.write((HANDSHAKE_PASSCODE + "\n").encode("utf-8"))
            ser.flush()
        except serial.SerialException as e:
            logging.error("Handshake write failed: %s", e)
            return False

        deadline = time.time() + HANDSHAKE_TIMEOUT
        while time.time() < deadline:
            try:
                raw = ser.readline()
            except serial.SerialException as e:
                logging.error("Handshake read failed: %s", e)
                return False
            if not raw:
                continue
            line = raw.decode("utf-8", errors="replace").strip()
            if line == HANDSHAKE_REPLY:
                logging.info("Handshake OK on %s (attempt %d)", ser.port, attempt)
                return True
            # Ignore other lines (e.g. stray output) while waiting for reply.
            logging.debug("Handshake: ignoring line: %r", line)

        logging.debug("Handshake attempt %d/%d on %s timed out", attempt, HANDSHAKE_ATTEMPTS, ser.port)

    return False


def serve(port_name):
    """Return True if handshake succeeded (and loop ran until disconnect), False otherwise."""
    logging.info("Connecting to %s @ %d baud", port_name, BAUD_RATE)
    try:
        ser = serial.Serial(port_name, BAUD_RATE, timeout=0.5)
    except (OSError, serial.SerialException) as e:
        logging.debug("Skipping %s: %s", port_name, e)
        return False

    with ser:
        # Give the board time to reset after the serial connection opens.
        time.sleep(2)
        ser.reset_input_buffer()

        if not handshake(ser):
            logging.info("Handshake failed on %s; skipping port.", port_name)
            return False

        logging.info("Connected. Waiting for commands...")

        while True:
            try:
                raw = ser.readline()
            except serial.SerialException as e:
                raise OSError(f"Serial read error: {e}") from e

            if not raw:
                continue

            line = raw.decode("utf-8", errors="replace").strip()
            if not line:
                continue

            logging.info("Received: %s", line)
            execute_command(line)


def main():
    setup_logging()
    logging.info("NFC Cartridge Daemon (serial) started")

    while True:
        ports = candidate_ports()
        if not ports:
            logging.info("No serial ports found, retrying in %ss...", RETRY_INTERVAL)

        verified = False
        for port in ports:
            try:
                if serve(port):
                    verified = True
                    break
            except (OSError, serial.SerialException) as e:
                logging.error("Device lost on %s: %s", port, e)
                verified = True  # was a verified reader that dropped; re-scan soon
            except KeyboardInterrupt:
                return

        if not verified:
            time.sleep(RETRY_INTERVAL)

    logging.info("Daemon stopped")


if __name__ == "__main__":
    main()

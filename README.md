# NFC_cartridge_system
An NFC-based cartridge system for physically storing commands, for example to launch games.

<img width="4000" height="3000" alt="IMG_20260719_194405" src="https://github.com/user-attachments/assets/77fad2dd-9465-4078-9841-0ea22415c16e" />

# THE CODE FOUND IN THIS REPOSITORY WAS FABRICATED BY AI
Just a warning, I take no credit in the making of the code you can download from here. I personally can't code as well as I'd need to make projects like these, but I try to use such projects as a way to learn how to code myself. I used 2 free LLMs to write the scripts for this project. If you feel like you can write better code for this, feel free to contact me in any way. I will gladly add it to this repo and give you full credit, because despite the fact that I use AI, I still think that human made anything is better by a long shot. 

## HARDWARE:
Arduino Pro Micro x1 (or other microcontroller that fits in the enclosure, for example the RP2040 Zero)

NFC Module V3 Elechouse x1

Standard sized LED x1

Standard (20 x 6 x 15mm) limit switch (no lever) x1

A few wires (preferably female jumper wires)

NFC stickers (25mm C) at least one

Plastic filament

3x10mm bolts (can be replaced with 3D printed pegs 3x13mm) x4

Hot glue sticks (optional)

## TOOLS:
3D printer (required)

Hot glue gun (optional)

Screwdriver (optional)

Sandpaper (optional)

2D printer (optional)

Permanent marker (optional)

## SOFTWARE:
Python 3 or newer

Arduino IDE or alternative

Linux (systemd) or Windows (10+)

## How it works (serial version)
This version uses USB serial instead of HID keyboard emulation:
- The Arduino reads the NFC tag when the button is pressed.
- It sends the command over serial as a single line (newline-terminated) at 115200 baud.
- A small PC daemon listens on the serial port and executes the received command.

**Handshake (safety):** after opening the serial port, the daemon sends `cartridge\n`. The Arduino replies with `yes`. The daemon will only execute commands from ports that pass this handshake, to avoid accidentally running lines from another serial device/project.

This avoids keyboard-layout issues and does not require PowerToys/rofi shortcuts.

## How to install PC client
### Windows:
1. Install Python 3 and make sure "Add Python to PATH" is checked.
2. Navigate to the `windows_daemon` directory and run `install.bat`.
   - Installs the `pyserial` dependency
   - Copies the daemon to `%LOCALAPPDATA%\nfc-cartridge`
   - Adds a startup entry so it runs at login
3. To run it immediately (without rebooting), run:
   `python %LOCALAPPDATA%\nfc-cartridge\nfc-cartridge-daemon.py`

Logs: `%TEMP%\nfc-cartridge.log`

To uninstall: run `windows_daemon\uninstall.bat` (removes the startup entry and installed files, and stops a running daemon; does not remove `pyserial`).

### Linux:
1. Navigate to the `linux_daemon` directory and run `./install.sh`.
   - Installs the `pyserial` dependency (user install)
   - Installs and enables a systemd user service
2. Check status with: `systemctl --user status nfc-cartridge.service`

Logs: `/tmp/nfc-cartridge.log`

To uninstall: `./linux_daemon/uninstall.sh` (stops/disables the service and removes the installed files; does not remove `pyserial`).

Note: your user may need permission to access serial devices (e.g. be in the `dialout` or `uucp` group, depending on distro). If the daemon can't open the port, add your user to the appropriate group and log out/in.

## How to flash the microcontroller
- **Any Arduino-compatible board** (Uno, Nano, Mega, ESP32, STM32, RP2040, SAMD, etc.) can be used with the generic sketches:
  - `cartridge_generic/cartridge_generic_spi.ino` (PN532 in SPI mode)
  - `cartridge_generic/cartridge_generic_i2c.ino` (PN532 in I2C mode)
  - Edit the pin definitions (`PN532_SS` / `PN532_IRQ` / `PN532_RESET`, `BUTTON`, `LED`, `LED_ACTIVE_LOW`) at the top for your board.
  - Make sure the board has a USB/serial port (hardware UART or native USB CDC) capable of 115200 baud, and match the PN532 logic voltage (3.3V on many modern boards).
  - On non-AVR boards, low-activity mode uses a short `delay(10)` yield instead of AVR `SLEEP_MODE_IDLE`; on AVR boards it uses idle sleep and disables the unused ADC.
- **Arduino Pro Micro / Leonardo** specific sketches are also available:
  - `cartridge_arduino_pro_micro/cartridge_arduino_pro_micro.ino` (SPI)
  - `cartridge_arduino_pro_micro_i2c/cartridge_arduino_pro_micro_i2c.ino` (I2C)
- Install the `Adafruit PN532` library (PlatformIO: declared in `platformio.ini`; copy your chosen `.ino` into `src/` to build with PlatformIO).
- Select the correct board/port in Arduino IDE / PlatformIO and upload.

## Wiring (Pro Micro / I2C example)
- SDA - GPIO2
- SCL - GPIO3
- LED VIN - GPIO10
- BUTTON - GPIO4 (or as defined in your sketch)
- Connect all grounds to the available GND pins on the microcontroller

Pin mappings vary by sketch/board — check the `#define` pins at the top of the sketch you use.

## Serial port selection (any board)
- By default, the daemons scan all available serial ports and use the one that passes the `cartridge` -> `yes` handshake.
- Because opening arbitrary serial ports can disturb other connected devices, you can pin the daemon to a specific port with the `CARTRIDGE_SERIAL_PORT` environment variable:
  - Linux: `CARTRIDGE_SERIAL_PORT=/dev/ttyACM0 ./linux_daemon/nfc-cartridge-daemon`
  - Windows (PowerShell, temporary): `$env:CARTRIDGE_SERIAL_PORT = "COM7"; python windows_daemon\nfc-cartridge-daemon.py`
  - For the systemd service, add `Environment=CARTRIDGE_SERIAL_PORT=/dev/ttyACM0` to a drop-in override.
  - For Windows auto-start, set `CARTRIDGE_SERIAL_PORT` as a user environment variable.

## How to create a cartridge:
Install NFC Tools or other such app that allows you to save plain text data to an NFC tag. Create a text record containing the command you want the tag to execute, and write the data to the tag.

The command is executed as-is:
- Linux: via `bash -c "<command>"`
- Windows: via `cmd.exe /c "<command>"`

### Note:
I do not plan to update this regularly. I allow anyone to update, remake, or repost this as long as you give proper credit. Even if you don't, I won't try to do anything about it.

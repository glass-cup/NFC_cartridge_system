#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "Installing nfc-cartridge-daemon..."

# ── Check required system tools ───────────────────────────────────────────────
missing=()
for cmd in python3 systemctl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    missing+=("$cmd")
  fi
done

if [ "${#missing[@]}" -gt 0 ]; then
  echo "ERROR: missing required command(s): ${missing[*]}" >&2
  echo "On a minimal Debian/Ubuntu system, install them with:" >&2
  echo "  sudo apt update" >&2
  echo "  sudo apt install -y python3 python3-pip python3-serial systemd" >&2
  exit 1
fi

# Helper: run a command as root (via sudo if available, or directly if already root).
as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    return 1
  fi
}

# ── Install daemon script ─────────────────────────────────────────────────────
mkdir -p "$HOME/.local/bin"
cp "$SCRIPT_DIR/nfc-cartridge-daemon" "$HOME/.local/bin/nfc-cartridge-daemon"
chmod +x "$HOME/.local/bin/nfc-cartridge-daemon"

# ── Install Python dependency (pyserial) ──────────────────────────────────────
echo "Checking Python dependency (pyserial)..."
if python3 -c "import serial, serial.tools.list_ports" >/dev/null 2>&1; then
  echo "  pyserial already available."
else
  echo "  pyserial not found; attempting install..."

  installed=false

  # Prefer apt on Debian/Ubuntu when available (works even without pip).
  if command -v apt-get >/dev/null 2>&1; then
    echo "  Trying: apt-get install python3-serial"
    if as_root apt-get update && as_root apt-get install -y python3-serial; then
      installed=true
    fi
  fi

  # Fall back to pip (user install).
  if [ "$installed" = false ] && python3 -m pip --version >/dev/null 2>&1; then
    echo "  Trying: python3 -m pip install --user pyserial"
    if python3 -m pip install --user pyserial; then
      installed=true
    fi
  fi

  # Last resort: ensure pip is available, then retry.
  if [ "$installed" = false ] && command -v apt-get >/dev/null 2>&1; then
    echo "  Trying to install python3-pip via apt..."
    if as_root apt-get install -y python3-pip && python3 -m pip install --user pyserial; then
      installed=true
    fi
  fi

  if [ "$installed" = false ]; then
    echo "ERROR: could not install pyserial automatically." >&2
    echo "Install it manually, then re-run this script:" >&2
    echo "  sudo apt install -y python3-serial" >&2
    echo "  # or: python3 -m pip install --user pyserial  (requires python3-pip)" >&2
    exit 1
  fi

  # Verify the module is actually importable.
  if ! python3 -c "import serial, serial.tools.list_ports" >/dev/null 2>&1; then
    echo "ERROR: pyserial install reported success but import still fails." >&2
    echo "Try: python3 -c \"import serial; print(serial.__file__)\"" >&2
    exit 1
  fi
  echo "  pyserial installed."
fi

# ── Install and start systemd user service ────────────────────────────────────
if [ ! -f "$SCRIPT_DIR/nfc-cartridge.service" ]; then
  echo "ERROR: missing $SCRIPT_DIR/nfc-cartridge.service" >&2
  exit 1
fi

echo "Installing systemd user service..."
mkdir -p "$HOME/.config/systemd/user"
cp "$SCRIPT_DIR/nfc-cartridge.service" "$HOME/.config/systemd/user/nfc-cartridge.service"

echo "Reloading systemd and enabling service..."
if ! systemctl --user daemon-reload; then
  echo "ERROR: 'systemctl --user' failed." >&2
  echo "Make sure you are running in a logged-in user session with systemd." >&2
  exit 1
fi
systemctl --user enable --now nfc-cartridge.service

echo "Done. Status:"
if ! systemctl --user is-active --quiet nfc-cartridge.service; then
  systemctl --user status nfc-cartridge.service --no-pager || true
  echo "WARNING: service is not active. Check logs with:" >&2
  echo "  journalctl --user -u nfc-cartridge.service -e" >&2
  exit 1
fi
systemctl --user is-active nfc-cartridge.service

echo ""
echo "Tip: if the daemon cannot open the serial port, add your user to the"
echo "     dialout group and log out/in: sudo usermod -aG dialout \$USER"

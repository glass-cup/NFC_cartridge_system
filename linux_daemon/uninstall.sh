#!/usr/bin/env bash
set -euo pipefail

echo "Uninstalling nfc-cartridge-daemon..."

# Stop and disable the user service if present.
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user disable --now nfc-cartridge.service 2>/dev/null || true
  rm -f "$HOME/.config/systemd/user/nfc-cartridge.service"
  systemctl --user daemon-reload 2>/dev/null || true
fi

rm -f "$HOME/.local/bin/nfc-cartridge-daemon"

echo "Removed daemon and service."
echo "Note: Python package 'pyserial' was not removed (it may be used by other software)."
echo "      Log file (if any): /tmp/nfc-cartridge.log"

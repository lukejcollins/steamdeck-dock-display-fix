#!/bin/bash
# Installs the Steam Deck docked external display resume fix (dp-revive).
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "This installer must run as root: sudo ./install.sh" >&2
    exit 1
fi

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Light sanity check — this fix targets SteamOS's gamescope.
if [ ! -x /usr/bin/gamescopectl ]; then
    echo "WARNING: /usr/bin/gamescopectl not found." >&2
    echo "         This fix is meant for SteamOS; continuing anyway." >&2
fi

install -m 0755 "$SRC_DIR/dp-revive.sh"       /etc/systemd/system/dp-revive.sh
install -m 0644 "$SRC_DIR/dp-revive.service"  /etc/systemd/system/dp-revive.service

systemctl daemon-reload
systemctl enable dp-revive.service

echo
echo "Installed dp-revive."
echo "  - Dock to an external display, suspend, then resume to test."
echo "  - Check the hook ran with:  journalctl -t dp-revive -b"
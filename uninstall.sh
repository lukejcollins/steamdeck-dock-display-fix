#!/bin/bash
# Removes the Steam Deck docked external display resume fix (dp-revive).
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "This uninstaller must run as root: sudo ./uninstall.sh" >&2
    exit 1
fi

systemctl disable --now dp-revive.service 2>/dev/null || true

rm -f /etc/systemd/system/dp-revive.sh
rm -f /etc/systemd/system/dp-revive.service

systemctl daemon-reload

echo "Removed dp-revive. External display resume fix uninstalled."
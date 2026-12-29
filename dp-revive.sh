#!/bin/bash
# dp-revive.sh - restore docked external display after resume.
# Power-cycles the external DRM output via gamescopectl WITHOUT restarting
# gamescope, so a running game is NOT interrupted.
# Based on ValveSoftware/gamescope#2597 (drm_sleep_external_screen recovery).

set -u
LOG_TAG="dp-revive"

# Wait for the kernel to re-establish the DP link after resume (up to ~25s)
DP_STATUS="disconnected"
for i in $(seq 1 25); do
    DP_STATUS="$(cat /sys/class/drm/card0-DP-1/status 2>/dev/null || echo disconnected)"
    [ "$DP_STATUS" = "connected" ] && break
    sleep 1
done

if [ "$DP_STATUS" != "connected" ]; then
    logger -t "$LOG_TAG" "DP-1 status=$DP_STATUS after wait; skipping power-cycle"
    exit 0
fi

# Resolve the gamescope wayland display socket name for the deck session
WD="$(grep -s '^GAMESCOPE_WAYLAND_DISPLAY=' /run/user/1000/gamescope-environment 2>/dev/null | cut -d= -f2-)"
WD="${WD:-gamescope-0}"

logger -t "$LOG_TAG" "DP-1 connected; power-cycling external screen (wayland=$WD)"

# Power-cycle the external display as the deck user (talks to gamescope)
sudo -u deck env XDG_RUNTIME_DIR=/run/user/1000 \
    DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus \
    GAMESCOPE_WAYLAND_DISPLAY="$WD" \
    /usr/bin/gamescopectl drm_sleep_external_screen 1 \
    && logger -t "$LOG_TAG" "external sleep OK" || logger -t "$LOG_TAG" "external sleep FAILED"

sleep 2

sudo -u deck env XDG_RUNTIME_DIR=/run/user/1000 \
    DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus \
    GAMESCOPE_WAYLAND_DISPLAY="$WD" \
    /usr/bin/gamescopectl drm_sleep_external_screen 0 \
    && logger -t "$LOG_TAG" "external wake OK; power-cycle complete" || logger -t "$LOG_TAG" "external wake FAILED"

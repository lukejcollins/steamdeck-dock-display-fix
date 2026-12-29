# Steam Deck: External Display Resume Fix (docked DisplayPort)

Fixes the external monitor staying **black after suspend/resume** on a Steam
Deck that's connected to a display over USB-C / DisplayPort (docked).

The Deck wakes up fine: audio, input and the running game all keep going, but
the external monitor never comes back. This repo installs a tiny systemd resume
hook that power-cycles the external output through gamescope so the picture
returns **without** restarting the game session.

---

## The problem

Suspend the Deck while it's docked to an external display, then resume it.

- The Deck wakes: fans spin, the power LED comes on, audio and controllers keep
  working.
- The **external monitor stays black**.
- Unplugging and replugging the USB-C cable brings the picture straight back,
  which proves the panel, cable and dock are all fine.

So this is not a hardware or link problem. It's a software re-init problem.

## Root cause

SteamOS's compositor, **gamescope**, does not re-enumerate the DisplayPort
connector after a resume.

- From the kernel's point of view the physical DP link is still up:
  `/sys/class/drm/card0-DP-1/status` reads `connected` the whole time.
- But gamescope has put the external output to sleep during suspend and never
  re-runs mode-setting on it when the system comes back, so nothing is ever
  scanned out to the monitor.

The obvious fix, restarting `gamescope-session.target`, *does* bring the
display back, but it tears down the Steam launch wrapper and **kills the game
you were playing**. That's not acceptable mid-session, so this repo avoids it.

## The fix

gamescope ships a recovery knob:

```
gamescopectl drm_sleep_external_screen <0|1>
```

Power-cycling it (send `1` to sleep the external screen, wait a moment, then
send `0` to wake it) makes gamescope re-initialize the external output
**without** restarting gamescope-session or touching the running game.

This repo installs a small systemd resume hook (`dp-revive`) that does exactly
that on every resume:

1. Wait for the DP connector to report `connected` (up to 25s).
2. Run `gamescopectl drm_sleep_external_screen 1`, sleep 2s, then `... 0`.
3. Log every step to the journal under the tag `dp-revive`.

Because it only power-cycles the external output, the game keeps running. This
was verified with a game (RetroArch) active across a full suspend/resume cycle:
the game survived and the external monitor came back.

## Requirements

- **SteamOS 3.9.x**: verified on build `20261217.1` (OLED "Galileo").
- **gamescope** with the `drm_sleep_external_screen` verb: verified on
  `3.16.30.2`. Check with `gamescopectl --help` if unsure.
- An external display connected over **USB-C / DisplayPort** (it shows up as
  `card0-DP-1`).
- **sudo**: the hook writes to `/etc/systemd/system` and runs `gamescopectl`
  as the desktop user.

## Install

```bash
git clone https://github.com/lukejcollins/steamdeck-dock-display-fix.git
cd steamdeck-dock-display-fix
sudo ./install.sh
```

Or do it by hand:

```bash
sudo cp dp-revive.sh dp-revive.service /etc/systemd/system/
sudo chmod 0755 /etc/systemd/system/dp-revive.sh
sudo systemctl daemon-reload
sudo systemctl enable dp-revive.service
```

## Verify

Dock the Deck to an external display, suspend it, then resume. The monitor
should come back within a few seconds. To confirm the hook actually ran:

```bash
journalctl -t dp-revive -b
```

You should see lines like:

```
dp-revive: DP-1 connected; power-cycling external screen (wayland=gamescope-0)
dp-revive: external sleep OK
dp-revive: external wake OK; power-cycle complete
```

## Uninstall

```bash
sudo ./uninstall.sh
```

## How it's wired

- `dp-revive.service` is a `Type=oneshot` unit with `WantedBy=suspend.target`,
  so it's pulled into the suspend/resume transaction and fires when the system
  comes back. `systemctl enable` creates the
  `/etc/systemd/system/suspend.target.wants/dp-revive.service` symlink.
- `ExecStartPre=/usr/bin/sleep 5` gives the display link a moment to settle
  after resume before the script starts polling the connector.
- `dp-revive.sh` runs `gamescopectl` as the **`deck`** user, because that verb
  needs the desktop session's D-Bus socket and Wayland display. That's why it
  wraps the call in `sudo -u deck env XDG_RUNTIME_DIR=... DBUS_SESSION_BUS_ADDRESS=...
  GAMESCOPE_WAYLAND_DISPLAY=...`.
- The Wayland display name is read from `/run/user/1000/gamescope-environment`
  (falling back to `gamescope-0`).

## Notes & limitations

- **No-op when undocked.** If nothing is connected to `DP-1`, the script waits
  up to 25s for the connector and then exits cleanly without doing anything.
- **Future SteamOS updates** could change the gamescope IPC surface. If the
  display ever stops recovering after an update, re-check
  `gamescopectl --help` for the current verb name.

## Credit / context

- The `drm_sleep_external_screen` recovery path is discussed in
  [ValveSoftware/gamescope#2597](https://github.com/ValveSoftware/gamescope/issues/2597).
- Diagnosed and verified on a **Steam Deck OLED** (SteamOS build `20261217.1`,
  gamescope `3.16.30.2`, kernel `7.2.15-valve-stable3.9`), December 2026.
# Changelog

## Unreleased

- Shell watchdog: `assets/watchdog.sh` in the shell dir restarts the shell when it crashes (gives up after 5 crashes in a row); no crash-reporter window on supervised restarts. Hyprland autostart, the restart keybinds and `shellscape shell -d` all use it, so it works without reinstalling the CLI.
- Shell re-locks on start when Hyprland reports the session locked: a crash on the lock screen no longer leaves the black "lockscreen app died" screen.
- Theme icons load on the GUI thread only: an async load racing a sync one inside KIconLoader segfaulted the shell at login.
- Idle lock off: nothing happens on idle. The power popup has a Lock button; suspend still locks.
- Dock: the app row centres in the free space between the left and right groups, so the gaps on both sides stay equal.
- Self-heal: the drawers window reloads itself when its size no longer matches the monitor (dock vanished after docked-mode scale changes).
- Dock crash fix: a window closed during the tooltip delay no longer leaves a destroyed toplevel in the preview list (segfault in the Repeater).
- Game workspaces: every window opened on a workspace that holds Steam or a Steam game floats; tiling resumes when Steam leaves.
- Docked mode script (`config/shellscape/docked.sh`, installed to `~/.local/bin/docked.sh`) and the per-machine `hypr-user.lua` hook are in the repo.
- Settings: Audio pane (output/input volume, mute, default device).
- Dashboard: VRAM gauge next to the GPU gauge.

## v2.1.0 — 2026-12-20

The taskbar release. Shellscape's bottom bar now does everything a desktop taskbar is
expected to do, the old left bar is gone for good, and Wi-Fi can be managed from
Settings.

### Taskbar
- Clicking an app finally works: it raises the window from any workspace. (A `focus()`
  function was shadowed by Item's `focus` property, so every click threw and launched a
  new window instead.)
- Click the focused app to minimize it; click again on its icon to restore. Apps with
  several windows cycle on click; scrolling over an icon also cycles.
- Running apps expand to show their name next to the icon.
- Right-click menu: New window, Pin / Unpin, Close window(s).
- Hover an app for a tooltip with a live preview of each window; click a preview to go
  to that window.
- Apps that ask for attention pulse until focused.
- Drag a pinned app left or right to reorder it.
- "Show desktop" sliver at the far right: parks every window of the workspace, click
  again to bring them back.
- Minimized apps are dimmed.

### Windows and workspaces
- `Super+N` minimizes the focused window, `Super+Shift+N` shows all minimized windows.
- Workspace overview on `Super+Tab` or a 4-finger swipe up: all ten workspaces with
  their windows. Click to switch, click a window to focus it, middle-click to close it,
  drag a window onto another workspace to move it.
- `Super+T` opens the system default terminal (`xdg-terminal-exec`) instead of a
  hardcoded one.

### Settings
- Settings > Network is a real Wi-Fi page: network list with signal and security,
  on/off switch, rescan, connect (asks for the password when needed), disconnect.
- The old left bar can no longer be dragged out from the left edge.

### Look
- Frame and outer gaps 10 % thinner (9 px).
- Screen timeout is now never: no DPMS off, no idle suspend. The 3-minute lock stays.

### Repo
- Nerd Font and the other vendored dependencies ship xz-compressed (`vendor/` is
  ~15 MB instead of ~140 MB), unpacked by the installer.

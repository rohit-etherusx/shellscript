#!/bin/sh
# Docked mode: laptop panel at 125%, mirrored to the TV over HDMI at 1080p, sound to the TV.
# `docked.sh --off` restores the default layout and the laptop speakers.
# Installed to ~/.local/bin/docked.sh; the rules file is loaded by ~/.config/shellscape/hypr-user.lua.
rules="$HOME/.config/shellscape/hypr-docked.lua"
sinks=$(pactl list short sinks | awk '{print $2}')
case "${1:-}" in
"")
    cat > "$rules" <<'LUA'
hl.monitor({ output = "eDP-1", mode = "1920x1080@165", position = "0x0", scale = 1.25 })
hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "auto", scale = 1, mirror = "eDP-1" })
-- X11 apps (VLC) render at native pixels; otherwise they are upscaled 1.25x and look pixelated.
hl.config({ xwayland = { force_zero_scaling = true } })
LUA
    sink=$(echo "$sinks" | grep -i hdmi | head -1)
    ;;
--off)
    rm -f "$rules"
    sink=$(echo "$sinks" | grep -iv hdmi | head -1)
    ;;
*)
    echo "usage: docked.sh [--off]" >&2
    exit 2
    ;;
esac
hyprctl reload
[ -n "$sink" ] || { echo "docked: no matching audio sink found" >&2; exit 1; }
# The mode switch re-probes the HDMI sound device, so the first set can be lost.
for _ in 1 2 3 4 5; do
    pactl set-default-sink "$sink" 2>/dev/null
    [ "$(pactl get-default-sink)" = "$sink" ] && exit 0
    sleep 1
done
echo "docked: could not switch audio to $sink" >&2
exit 1

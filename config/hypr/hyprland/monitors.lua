-- Every monitor at its preferred mode. Add per-output entries in ~/.config/shellscape/hypr-user.lua:
--   hl.monitor({ output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = 1 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
-- Laptop panel: 1080p at 120 % zoom (1600x900 logical). 1.16 is not valid for 1080p; Hyprland rounds it to 1.2.
hl.monitor({ output = "eDP-1", mode = "1920x1080@165", position = "0x0", scale = 1.2 })

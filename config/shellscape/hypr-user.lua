-- Docked mode (TV mirror): ~/.local/bin/docked.sh creates this file, `docked --off` removes it.
local docked = os.getenv("HOME") .. "/.config/shellscape/hypr-docked.lua"
local f = io.open(docked, "r")
if f then f:close() dofile(docked) end

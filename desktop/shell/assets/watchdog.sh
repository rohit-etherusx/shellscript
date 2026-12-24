#!/bin/sh
# Run the shell and restart it when it crashes (non-zero exit). `qs -c shellscape kill` exits 0
# and ends the loop; so does a second copy of this script (qs -n refuses a duplicate instance).
# 5 crashes inside 30 s each means a broken config: stop.
# Lives in the shell dir so it is live without reinstalling the CLI.

# No crash-reporter window on every restart; systemd-coredump still keeps the core (coredumpctl).
export QS_DISABLE_CRASH_HANDLER=1

n=0
while :; do
    s=$(date +%s)
    qs -c shellscape -n "$@" >/dev/null 2>&1 && exit 0
    if [ $(($(date +%s) - s)) -lt 30 ]; then n=$((n + 1)); else n=0; fi
    if [ "$n" -ge 5 ]; then
        hyprctl notify 3 15000 "rgb(ff5555)" "Shellscape shell crashed 5 times, giving up. Restart: Ctrl+Super+Alt+R"
        exit 1
    fi
    sleep 1
done

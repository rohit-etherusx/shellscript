import os
import subprocess
from argparse import Namespace

from shellscape.utils.paths import c_cache_dir


class Command:
    args: Namespace

    def __init__(self, args: Namespace) -> None:
        self.args = args

    def run(self) -> None:
        if self.args.show:
            # Print the ipc
            self.print_ipc()
        elif self.args.log:
            # Print the log
            self.print_log()
        elif self.args.kill:
            # Kill the shell
            self.shell("kill")
        elif self.args.message:
            # Send a message
            self.message(*self.args.message)
        else:
            # Start the shell
            args = ["qs", "-c", "shellscape", "-n"]
            if self.args.log_rules:
                args.extend(["--log-rules", self.args.log_rules])
            if self.args.daemon:
                # Supervise: restart the shell when it crashes (non-zero exit). `shellscape shell -k`
                # exits 0 and ends the loop. 5 crashes inside 30 s each means a broken config: stop.
                loop = (
                    'n=0; while :; do s=$(date +%s); "$@" && exit 0;'
                    ' if [ $(( $(date +%s) - s )) -lt 30 ]; then n=$((n + 1)); else n=0; fi;'
                    ' [ "$n" -ge 5 ] && { hyprctl notify 3 15000 "rgb(ff5555)" "Shellscape shell crashed 5 times, giving up. Run: shellscape shell -d"; exit 1; };'
                    " sleep 1; done"
                )
                # No crash-reporter window on every restart; systemd-coredump still keeps the core (coredumpctl).
                env = {**os.environ, "QS_DISABLE_CRASH_HANDLER": "1"}
                subprocess.Popen(["sh", "-c", loop, "sh", *args], env=env, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            else:
                shell = subprocess.Popen(args, stdout=subprocess.PIPE, universal_newlines=True)
                for line in shell.stdout:
                    if self.filter_log(line):
                        print(line, end="")

    def shell(self, *args: list[str]) -> str:
        return subprocess.check_output(["qs", "-c", "shellscape", *args], text=True)

    def filter_log(self, line: str) -> bool:
        return f"Cannot open: file://{c_cache_dir}/imagecache/" not in line

    def print_ipc(self) -> None:
        print(self.shell("ipc", "show"), end="")

    def print_log(self) -> None:
        if self.args.log_rules:
            log = self.shell("log", "-r", self.args.log_rules)
        else:
            log = self.shell("log")
        # FIXME: remove when logging rules are added/warning is removed
        for line in log.splitlines():
            if self.filter_log(line):
                print(line)

    def message(self, *args: list[str]) -> None:
        print(self.shell("ipc", "call", *args), end="")

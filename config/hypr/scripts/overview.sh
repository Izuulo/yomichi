#!/bin/sh
# Super+Tab: toggle Mission Control (quickshell config "overview"); starts the daemon if it isn't running.
qs -c overview ipc call overview toggle >/dev/null 2>&1 && exit 0
~/.config/hypr/scripts/overview-daemon.sh >/dev/null 2>&1
for _ in 1 2 3 4 5 6 7 8 9 10; do
    sleep 0.15
    qs -c overview ipc call overview open >/dev/null 2>&1 && exit 0
done

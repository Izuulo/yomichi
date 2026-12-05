#!/usr/bin/env bash
# Opens Spotlight (dev daemon must run with SPOTLIGHT_NOFOCUS=1), types $1, screenshots its monitor
# to the scratchpad, closes it again. Look at the PNG to check the look.
set -euo pipefail
out=/tmp/claude-1000/s/839023557214/scratchpad/spotlight-${2:-shot}.png
qs -c spotlight ipc call -- spotlight show   # "--" needed: bare `show` is a qs subcommand
qs -c spotlight ipc call spotlight setText "$1"
sleep 0.8
mon=$(qs -c spotlight ipc call spotlight dump | jq -r .screen)
grim -o "$mon" "$out"
qs -c spotlight ipc call spotlight hide
echo "$out"

#!/usr/bin/env bash
# Opens Spotlight (dev daemon must run with SPOTLIGHT_NOFOCUS=1), types $1, screenshots its monitor to
# $SHOT_DIR (default $TMPDIR or /tmp), closes it again. "face:<id>[:<arg>]" as $1 opens that face instead of typing.
# Look at the PNG to check the look.
set -euo pipefail
out=${SHOT_DIR:-${TMPDIR:-/tmp}}/spotlight-${2:-shot}.png
qs -c spotlight ipc call -- spotlight show   # "--" needed: bare `show` is a qs subcommand
if [[ $1 == face:* ]]; then f=${1#face:}; qs -c spotlight ipc call spotlight faceWith "${f%%:*}" "${f#*:}"
else qs -c spotlight ipc call spotlight setText "$1"; fi
sleep "${WAIT:-0.8}"
mon=$(qs -c spotlight ipc call spotlight dump | jq -r .screen)
grim -o "$mon" "$out"
qs -c spotlight ipc call spotlight hide
echo "$out"

#!/usr/bin/env bash
# Super+V: clipboard history in Spotlight (the # prefix). fuzzel + cliphist if the daemon isn't running.
if ! qs -c spotlight ipc call spotlight open '#' 2>/dev/null; then
  pkill fuzzel || cliphist list | fuzzel --dmenu --prompt '  ' | cliphist decode | wl-copy
fi

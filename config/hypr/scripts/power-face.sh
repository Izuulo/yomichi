#!/usr/bin/env bash
# ⏻ waybar pill: open Spotlight's power face (toggles it closed if already showing).
# Falls back to the fuzzel power menu when the Spotlight daemon isn't running.
state=$(qs -c spotlight ipc call spotlight dump 2>/dev/null) || exec ~/.config/hypr/scripts/powermenu.sh
if [[ $state == *'"open":true'* && $state == *'"face":"power"'* ]]; then
  qs -c spotlight ipc call spotlight hide
else
  qs -c spotlight ipc call spotlight face power
fi

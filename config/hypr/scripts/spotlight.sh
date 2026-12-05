#!/usr/bin/env bash
# Super tap / Super+Space: toggle Spotlight (qs -c spotlight daemon). rofi if the daemon isn't running.
if ! qs -c spotlight ipc call spotlight toggle 2>/dev/null; then
  pkill -x rofi || rofi -show drun
fi

#!/bin/sh
# greetd's greeter command (/etc/greetd/qs-greeter/session.sh). Runs the Hyprland that hosts the Quickshell
# login screen. If that falls over without logging anyone in, drop to a plain text login (agreety) instead of
# looping a black screen, so you can always get in.
export XDG_CACHE_HOME=/var/cache/qs-greeter XDG_CONFIG_HOME=/var/cache/qs-greeter/config XDG_DATA_HOME=/var/cache/qs-greeter/data
LOG=/var/cache/qs-greeter/greeter.log
rm -f "$XDG_RUNTIME_DIR/qs-greeter.ok"
start=$(date +%s)
Hyprland -c /etc/greetd/qs-greeter/hyprland.lua >"$LOG" 2>&1
[ -e "$XDG_RUNTIME_DIR/qs-greeter.ok" ] && exit 0
echo "qs greeter failed after $(( $(date +%s) - start ))s, falling back to agreety" >>"$LOG"
exec agreety --cmd start-hyprland

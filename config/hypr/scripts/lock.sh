#!/usr/bin/env bash
# Lock the session with the Quickshell lock screen (~/.config/quickshell/lockscreen).
# Safety net: if it doesn't confirm the lock within 3 s, or dies while locked (crash, killed),
# hyprlock takes over the lock (needs misc.allow_session_lock_restore = true in hyprland.lua).
R="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
pidof hyprlock >/dev/null && exit 0
pgrep -f 'quickshell.*-c lockscreen|qs -c lockscreen' >/dev/null && exit 0

rm -f "$R/qs-lockscreen.locked" "$R/qs-lockscreen.unlocked"
qs -c lockscreen >/dev/null 2>&1 &
pid=$!

for _ in $(seq 30); do
    [ -f "$R/qs-lockscreen.locked" ] && break
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.1
done
if [ ! -f "$R/qs-lockscreen.locked" ]; then
    kill "$pid" 2>/dev/null
    exec hyprlock
fi

wait "$pid"
if [ ! -f "$R/qs-lockscreen.unlocked" ]; then
    # quickshell went away without unlocking -> screen is still locked; hand it to hyprlock
    exec hyprlock
fi
rm -f "$R/qs-lockscreen.locked" "$R/qs-lockscreen.unlocked"

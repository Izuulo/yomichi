#!/usr/bin/env bash
# Which bar runs: menubar or waybar. Called by hyprland.lua (login, Ctrl+Super+R, notification binds).
#   bar.sh start            login: start the chosen bar (+ mako unless menubar owns notifications)
#   bar.sh use menubar|waybar   switch now and remember it (~/.config/menubar/bar)
#   bar.sh restart          restart the current bar
#   bar.sh edit             bar edit mode ("bar settings" in Spotlight); switches to menubar first if needed
#   bar.sh notify-restore | notify-dismiss   Super+Shift+N / Ctrl+Alt+C, for whichever shows notifications
# If menubar doesn't come up within 4 s, waybar starts instead so there's always a bar.
conf="$HOME/.config/menubar"
here="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
choice=$(cat "$conf/bar" 2>/dev/null || echo waybar)
server=$(jq -r '.notifications.server // false' "$conf/settings.json" 2>/dev/null || echo false)

running_menubar() { qs -c menubar ipc show >/dev/null 2>&1; }

# qs kill returns before the old instance is gone, and `-n` makes a new one quit while it's still there: wait it out
stop_menubar() {
    qs kill -c menubar >/dev/null 2>&1
    for _ in $(seq 25); do running_menubar || return 0; sleep 0.2; done
}
start_menubar() {
    pkill -x waybar
    stop_menubar
    FONTCONFIG_FILE="$here/fonts/fonts.conf" qs -c menubar -d -n >/dev/null 2>&1
    for _ in $(seq 20); do running_menubar && return 0; sleep 0.2; done
    notify-send -a menubar "menubar didn't start" "Falling back to waybar (log: qs log -c menubar)"
    setsid -f waybar >/dev/null 2>&1
}
start_waybar() {
    stop_menubar
    pkill -x waybar; setsid -f waybar >/dev/null 2>&1
}
mako_if_needed() {
    if [ "$choice" = menubar ] && [ "$server" = true ]; then pkill -x mako; return; fi
    pgrep -x mako >/dev/null || setsid -f mako >/dev/null 2>&1
}

case "$1" in
    start|restart)
        if [ "$choice" = menubar ]; then start_menubar; else start_waybar; fi
        mako_if_needed ;;
    use)
        case "$2" in menubar|waybar) ;; *) echo "usage: bar.sh use menubar|waybar" >&2; exit 2 ;; esac
        mkdir -p "$conf"; echo "$2" > "$conf/bar"; choice=$2
        if [ "$2" = menubar ]; then start_menubar; else start_waybar; fi
        mako_if_needed ;;
    edit)
        if ! running_menubar; then
            mkdir -p "$conf"; echo menubar > "$conf/bar"; choice=menubar
            start_menubar; mako_if_needed
        fi
        qs -c menubar ipc call menubar edit ;;
    notify-restore)
        if [ "$choice" = menubar ] && [ "$server" = true ]; then qs -c menubar ipc call menubar restoreNotification; else makoctl restore; fi ;;
    notify-dismiss)
        if [ "$choice" = menubar ] && [ "$server" = true ]; then qs -c menubar ipc call menubar dismissNotifications; else makoctl dismiss --all; fi ;;
    *) sed -n 2,8p "$0"; exit 2 ;;
esac

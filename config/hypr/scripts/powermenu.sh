#!/usr/bin/env bash
# Power menu (Ctrl+Alt+Delete or the ⏻ pill)
pkill fuzzel && exit 0
choice=$(printf '%s\n' "  Lock" "  Suspend" "󰍃  Log out" "  Reboot" "  Shut down" \
    | fuzzel --dmenu --prompt "  " --lines 5 --width 20) || exit 0
case "$choice" in
    *Lock)       ~/.config/hypr/scripts/lock.sh ;;
    *Suspend)    systemctl suspend ;;
    *"Log out")  hyprctl dispatch "hl.dsp.exit()" ;;
    *Reboot)     systemctl reboot ;;
    *"Shut down") systemctl poweroff ;;
esac

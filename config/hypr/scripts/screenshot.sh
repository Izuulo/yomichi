#!/usr/bin/env bash
# screenshot.sh screen|region -> ~/Pictures/Screenshots + clipboard
set -uo pipefail
dir="$HOME/Pictures/Screenshots"; mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"
case "${1:-region}" in
    screen)
        mon=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
        grim -o "$mon" "$file" ;;
    region)
        hyprpicker -r -z & freeze=$!      # freeze the screen while selecting
        sleep 0.15
        geo=$(slurp -d -b 00000066 -c ffffffcc -w 2); rc=$?
        [ $rc -eq 0 ] && grim -g "$geo" "$file"
        kill $freeze 2>/dev/null
        [ $rc -eq 0 ] || exit 0 ;;
esac
wl-copy --type image/png < "$file"
notify-send -a Screenshot -i "$file" "Screenshot copied" "$(basename "$file")"

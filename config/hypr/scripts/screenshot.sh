#!/usr/bin/env bash
# screenshot.sh screen|region|window|edit -> ~/Pictures/Screenshots + clipboard
#   screen  focused monitor                         (Print)
#   region  drag a box, screen frozen meanwhile     (Super+Shift+S)
#   window  the focused window                      (Alt+Print)
#   edit    drag a box, then annotate it in Satty   (Super+Shift+A)
#           Satty: Enter = copy + save + close, Ctrl+S = save, Esc = close.
set -uo pipefail
dir="$HOME/Pictures/Screenshots"; mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

pick_region() {   # prints a slurp geometry, screen frozen while selecting; non-zero exit = cancelled
    hyprpicker -r -z & local freeze=$!
    sleep 0.15
    local geo rc
    geo=$(slurp -d -b 00000066 -c ffffffcc -w 2); rc=$?
    kill $freeze 2>/dev/null
    [ $rc -eq 0 ] && echo "$geo"
    return $rc
}

case "${1:-region}" in
    screen)
        mon=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
        grim -o "$mon" "$file" ;;
    region)
        geo=$(pick_region) || exit 0
        grim -g "$geo" "$file" ;;
    window)
        geo=$(hyprctl -j activewindow | jq -r 'select(.at) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
        [ -n "$geo" ] || exit 0
        grim -g "$geo" "$file" ;;
    edit)
        geo=$(pick_region) || exit 0
        grim -g "$geo" - | satty --filename - --output-filename "$file" \
            --copy-command wl-copy --save-after-copy --early-exit \
            --actions-on-enter save-to-clipboard --initial-tool arrow --corner-radius 6
        exit 0 ;;
    *) echo "usage: $0 screen|region|window|edit" >&2; exit 2 ;;
esac
wl-copy --type image/png < "$file"
notify-send -a Screenshot -i "$file" "Screenshot copied" "$(basename "$file")"

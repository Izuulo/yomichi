#!/usr/bin/env bash
# wallpaper.sh [--random | --pick | --restore | /path/to/image]
# Sets the wallpaper with awww and regenerates all colours with matugen.
set -uo pipefail
DIR="$HOME/Pictures/Wallpapers"
STATE="$HOME/.cache/hypr-wallpaper"
DEFAULT="$DIR/wallhaven-k8rw5d.webp"

list() { find "$DIR" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | sort; }
current() { [ -f "$STATE" ] && cat "$STATE"; }

apply() {
    local img="$1" transition="${2:-grow}"
    [ -f "$img" ] || { notify-send "Wallpaper" "Not found: $img"; exit 1; }
    # Prefer skwd-wall so it knows the current wallpaper; skwd-colors.py then runs matugen.
    if [ "$transition" != none ] && skwd wall apply "{\"type\":\"static\",\"path\":\"$img\"}" >/dev/null 2>&1; then
        return
    fi
    awww img "$img" --resize crop --transition-type "$transition" --transition-pos 0.5,0.5 \
        --transition-duration 0.7 --transition-fps 120
    "$HOME/.config/hypr/scripts/recolour.py" "$img"
}

case "${1:---random}" in
    --random)  apply "$(list | grep -vxF "$(current)" | shuf -n1)" ;;
    --pick)    pkill fuzzel
               name=$(list | xargs -n1 basename | fuzzel --dmenu --prompt "  ") || exit 0
               apply "$DIR/$name" ;;
    --restore) img=$(current); [ -f "$img" ] || img="$DEFAULT"
               if [ -f "$HOME/.config/hypr/colors.lua" ]; then
                   awww img "$img" --resize crop --transition-type none
               else
                   apply "$img" none
               fi ;;
    *)         apply "$1" ;;
esac

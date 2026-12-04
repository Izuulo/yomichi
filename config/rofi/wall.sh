#!/bin/sh
# Crops the current wallpaper into the rofi side panel image (run by matugen after every wallpaper change).
src=$(readlink -f "$HOME/.cache/hypr-wallpaper-current") || exit 0
mkdir -p "$HOME/.cache/rofi"
magick "$src" -resize 400x560^ -gravity center -extent 400x560 "$HOME/.cache/rofi/wall.png.tmp" &&
    mv "$HOME/.cache/rofi/wall.png.tmp" "$HOME/.cache/rofi/wall.png"

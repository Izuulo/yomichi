#!/usr/bin/env bash
# Turn the user's black-on-white art screenshot into accent-coloured lines on transparency for fastfetch.
# Run by matugen (fastfetch template post_hook) so it follows the wallpaper colour.
src=~/.config/fastfetch/art/source-screenshot.png
out=~/.config/fastfetch/art/logo.png
hex=$(grep -oE '"keys": "#[0-9a-fA-F]{6}"' ~/.config/fastfetch/config.jsonc | grep -oE '#[0-9a-fA-F]{6}')
magick "$src" -crop 310x432+268+18 +repage -colorspace gray -negate -level 10%,70% \
    \( +clone -fill "${hex:-#ffffff}" -colorize 100 \) +swap -compose CopyOpacity -composite "$out"

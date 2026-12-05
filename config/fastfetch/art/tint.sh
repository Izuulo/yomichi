#!/usr/bin/env bash
# Theme accent for the fastfetch logo (logo.txt, braille art), run by matugen (fastfetch template post_hook):
#   theme-mode wallpaper -> matugen primary (the "keys" colour in config.jsonc)
#   theme-mode mono, or a grey primary -> red #e94646
# Writes it into the logo's colour "1" in config.jsonc. The nvim dashboard uses the same rule (plugins/colorscheme.lua).
cfg=~/.config/fastfetch/config.jsonc
hex=$(grep -oE '"keys": "#[0-9a-fA-F]{6}"' "$cfg" | grep -oE '#[0-9a-fA-F]{6}')
mode=$(cat ~/.cache/hypr-theme-mode 2>/dev/null)
accent=$(python3 - "${hex:-#ffffff}" "$mode" <<'PY'
import sys, colorsys
h, mode = sys.argv[1], sys.argv[2].strip()
r, g, b = (int(h[i:i+2], 16) / 255 for i in (1, 3, 5))
sat = colorsys.rgb_to_hls(r, g, b)[2]
print("#e94646" if mode == "mono" or sat < 0.08 else h.lower())
PY
)
sed -i -E "0,/\"color\": \{ \"1\": \"#[0-9a-fA-F]{6}\" \}/s//\"color\": { \"1\": \"$accent\" }/" "$cfg"
echo "fastfetch logo accent $accent (mode=${mode:-wallpaper})"

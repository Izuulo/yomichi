#!/usr/bin/env bash
# Fastfetch logo: kaguya-source.png (dot art on a flat #18181c background) -> logo.png on transparency.
# White dots stay white; the eyes + ribbon take the theme accent:
#   theme-mode wallpaper -> matugen primary (the "keys" colour in config.jsonc)
#   theme-mode mono, or a colourless wallpaper (grey primary) -> red #e94646
# Run by matugen (fastfetch template post_hook). The nvim dashboard uses the same rule (plugins/colorscheme.lua).
src=~/.config/fastfetch/art/kaguya-source.png
out=~/.config/fastfetch/art/logo.png
hex=$(grep -oE '"keys": "#[0-9a-fA-F]{6}"' ~/.config/fastfetch/config.jsonc | grep -oE '#[0-9a-fA-F]{6}')
mode=$(cat ~/.cache/hypr-theme-mode 2>/dev/null)
python3 - "$src" "$out" "${hex:-#ffffff}" "$mode" <<'PY'
import sys, colorsys
from PIL import Image
src, out, hexc, mode = sys.argv[1:5]
RED = (0xe9, 0x46, 0x46)
prim = tuple(int(hexc[i:i+2], 16) for i in (1, 3, 5))
_, _, sat = colorsys.rgb_to_hls(*(c / 255 for c in prim))
accent = RED if mode.strip() == "mono" or sat < 0.08 else prim

# where red belongs in the source: the two eyes and the ribbon (x,y boxes in kaguya-source.png pixels)
KEEP = [(100, 190, 165, 285), (270, 190, 355, 290), (395, 150, 625, 500)]
def keep(x, y): return any(a <= x <= c and b <= y <= d for a, b, c, d in KEEP)

bg = (24, 24, 28)
im = Image.open(src).convert("RGB"); px = im.load(); w, h = im.size
o = Image.new("RGBA", (w, h)); op = o.load()
for y in range(h):
    for x in range(w):
        r, g, b = px[x, y]
        a = max(0.0, min(1.0, 1.15 * max((v - k) / (255 - k) for v, k in zip((r, g, b), bg))))
        if a < 0.06:
            op[x, y] = (0, 0, 0, 0); continue
        col = accent if (r - g > 40 and keep(x, y)) else (240, 240, 245)
        op[x, y] = col + (round(a * 255),)
o.save(out)
print(f"fastfetch art accent {'#%02x%02x%02x' % accent} (mode={mode.strip() or 'wallpaper'})")
PY

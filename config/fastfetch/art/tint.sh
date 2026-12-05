#!/usr/bin/env bash
# Fastfetch logo: kaguya-source.png (dot art on a flat #18181c background) -> logo.png on transparency,
# keeping its own white + red. Run by matugen (fastfetch template post_hook); it no longer tints.
# The old wallpaper-tinted art is source-screenshot.png (see git history of this script).
src=~/.config/fastfetch/art/kaguya-source.png
out=~/.config/fastfetch/art/logo.png
python3 - "$src" "$out" <<'PY'
import sys
from PIL import Image
bg = (24, 24, 28)
im = Image.open(sys.argv[1]).convert("RGB")
px = im.load(); w, h = im.size
out = Image.new("RGBA", (w, h)); op = out.load()
for y in range(h):
    for x in range(w):
        c = px[x, y]
        # how far this pixel is from the background, as coverage (1 = solid dot)
        a = max((c[i] - bg[i]) / (255 - bg[i]) for i in range(3))
        a = max(0.0, min(1.0, a * 1.15))
        if a < 0.06:
            op[x, y] = (0, 0, 0, 0); continue
        # un-blend from the background so dot edges keep their colour
        col = tuple(max(0, min(255, round((c[i] - bg[i] * (1 - a)) / a))) for i in range(3))
        op[x, y] = col + (round(a * 255),)
out.save(sys.argv[2])
PY

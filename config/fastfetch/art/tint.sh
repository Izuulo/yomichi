#!/usr/bin/env bash
# Fastfetch logo: the selected braille art library/<name>.txt -> logo.png, one pixel block per braille dot so
# kitty can draw it smaller than text without dropping dots. Dots take the terminal's text colour (color.sh:
# light text on dark, dark text on light; library/<name>.color can set another colour or "accent").
# Run by matugen (fastfetch template post_hook), and by the fish function when the colour it should have
# changed (Caelestia switching light/dark). The nvim dashboard shows the same logo.png.
# The selected name is in ~/.cache/fastfetch-art (default "yoru"); set it with `fastfetch art <name>`.
# Plain-text (non-braille) art is left alone: the fish function shows it as text, and logo.png is not touched.
art=~/.config/fastfetch/art
name=$(cat ~/.cache/fastfetch-art 2>/dev/null)
src=$art/library/${name:-yoru}.txt
[ -f "$src" ] || src=$art/library/yoru.txt
name=$(basename "$src" .txt)
# INVERT=1 swaps lit and unlit dots (art made for a light background reads better that way on a dark terminal).
# Saved per art in ~/.cache/fastfetch-invert.d/<name> (1/0, default 0 = as the file is drawn); set it with
# `fastfetch inv|reg|flip` (fish function), which only changes the art in use.
INVERT=$(cat ~/.cache/fastfetch-invert.d/"$name" 2>/dev/null || echo 0)
hex=$("$art/color.sh" "$name")
mkdir -p ~/.cache/fastfetch-shown
# What logo.png was drawn as: the fish function redraws it when this no longer matches.
echo "$name $INVERT $hex" >~/.cache/fastfetch-logo.stamp
python3 - "$src" "$art/logo.png" "$hex" "$INVERT" ~/.cache/fastfetch-shown/"$name".txt <<'PY'
import sys
from PIL import Image, ImageDraw
src, out, h = sys.argv[1], sys.argv[2], sys.argv[3]
invert = sys.argv[4] == "1"
accent = tuple(int(h[i:i+2], 16) for i in (1, 3, 5))

text = open(src, encoding="utf-8").read()
if not any(0x2801 <= ord(c) <= 0x28FF for c in text):
    print("fastfetch art %s is plain text: shown as text, logo.png left as is" % src)
    sys.exit(0)
lines = text.rstrip("\n").split("\n")
cols = max(len(l) for l in lines)
# The art as it is shown, as text (padded, inverted if set): the fish function shows braille art as text in the
# terminal (sharper than the image), and only uses logo.png for art with a .size file and for the nvim dashboard.
shown = []
for l in lines:
    row = ""
    for ch in l.ljust(cols, "\u2800"):
        o = ord(ch) - 0x2800
        row += chr(0x2800 + ((o if 0 <= o <= 0xFF else 0) ^ (0xFF if invert else 0)))
    shown.append(row)
open(sys.argv[5], "w", encoding="utf-8").write("\n".join(shown) + "\n")
# braille dot bits: (dx, dy) for bits 0..7
BITS = [(0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (1, 2), (0, 3), (1, 3)]
# Dot pitch in pixels, across and down. A terminal cell is about 9x21 px and holds 2x4 braille dots, so the dots
# sit 4.5 px apart across and 5.25 px down: 6:7 keeps the image in the same proportions as the art shown as
# text (a square grid made it ~15% too wide). Dots fill their pitch (no gap: a gap moirés when kitty scales it).
PX, PY = 6, 7
im = Image.new("RGBA", (cols * 2 * PX, len(lines) * 4 * PY), (0, 0, 0, 0))
dr = ImageDraw.Draw(im)
for y, line in enumerate(lines):
    for x, ch in enumerate(line.ljust(cols, "\u2800")):
        o = ord(ch) - 0x2800
        if not 0 <= o <= 0xFF:
            o = 0
        if invert:
            o ^= 0xFF
        for bit, (dx, dy) in enumerate(BITS):
            if o >> bit & 1:
                px, py = (x * 2 + dx) * PX, (y * 4 + dy) * PY
                dr.rectangle([px, py, px + PX - 1, py + PY - 1], fill=accent + (255,))
im.save(out)
print("fastfetch logo colour #%02x%02x%02x" % accent)
PY

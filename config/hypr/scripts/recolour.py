#!/usr/bin/env python3
"""recolour.py IMAGE [--dry-run] -> pick the wallpaper's main colour and regenerate every matugen template from it.

- Main colour = the colour covering the most area while still clearly coloured (greys/near-black/white weigh less).
- Uses matugen's "fidelity" scheme, which keeps the accent close to that real colour
  (the default "tonal spot" scheme washes everything into pastel).
- Nearly colourless wallpapers (< 4% clearly coloured pixels) get the "monochrome" scheme: white/grey accents
  instead of an accent invented from a faint tint.
theme-mode mono (~/.cache/hypr-theme-mode) forces the monochrome scheme on any wallpaper.
--dry-run prints the decision and the resulting primary without applying anything."""
import colorsys, json, os, re, subprocess, sys, tempfile

HOME = os.path.expanduser("~")
COLOURFUL_MIN = 0.04
MUTED_FILL = 0.5      # ...or >= 50% of pixels faintly coloured (chroma > 0.08)

def histogram(img):
    # ImageMagick's "[0]" frame selector breaks .webp on this build, so only use it for gifs;
    # fall back to an ffmpeg-decoded frame if ImageMagick can't read the file at all.
    src = img + "[0]" if img.lower().endswith(".gif") else img
    args = ["-resize", "128x128!", "-colors", "16", "-format", "%c", "histogram:info:-"]
    out = subprocess.run(["magick", src, *args], capture_output=True, text=True).stdout
    if not out.strip():
        with tempfile.TemporaryDirectory() as d:
            png = os.path.join(d, "f.png")
            subprocess.run(["ffmpeg", "-v", "error", "-i", img, "-frames:v", "1", "-y", png])
            out = subprocess.run(["magick", png, *args], capture_output=True, text=True).stdout
    for line in out.splitlines():
        m = re.search(r"^\s*(\d+):.*?#([0-9A-Fa-f]{6})", line)
        if m:
            yield int(m.group(1)), m.group(2).lower()

def analyse(img):
    total, colourful, muted, best, best_score = 0, 0, 0, None, -1.0
    for n, hx in histogram(img):
        r, g, b = (int(hx[i:i + 2], 16) / 255 for i in (0, 2, 4))
        light = colorsys.rgb_to_hls(r, g, b)[1]
        chroma = max(r, g, b) - min(r, g, b)
        total += n
        if chroma > 0.12 and 0.1 < light < 0.9:
            colourful += n
        if chroma > 0.08 and 0.1 < light < 0.9:
            muted += n
        score = n * (chroma ** 1.5) * (1 if 0.1 < light < 0.9 else 0.15)
        if score > best_score:
            best, best_score = hx, score
    if not total:
        return None, None, 0.0
    share = colourful / total
    # a flat muted colour covering most of the picture (e.g. a dusty green background) still counts as coloured
    if share < COLOURFUL_MIN and muted / total < MUTED_FILL:
        return "#808080", "scheme-monochrome", share
    return "#" + best, "scheme-fidelity", share

img = os.path.abspath(sys.argv[1])
dry = "--dry-run" in sys.argv
colour, scheme, share = analyse(img)
# theme-mode (~/.local/bin/theme-mode): "mono" forces the white-on-dark look on every wallpaper
try:
    with open(f"{HOME}/.cache/hypr-theme-mode") as f:
        if f.read().strip() == "mono":
            colour, scheme = "#808080", "scheme-monochrome"
except OSError:
    pass
# contrast -0.3 = truer, less pastel accents; monochrome keeps 0 so it stays crisp white instead of dull grey
base = ["matugen", "-q", "-c", f"{HOME}/.config/matugen/config.toml", "-m", "dark",
        "--contrast", "0" if scheme == "scheme-monochrome" else "-0.3"]
if colour:
    cmd = base + ["-t", scheme, "color", "hex", colour]
else:
    cmd = base + ["-t", "scheme-fidelity", "image", "--prefer", "saturation", img]

if dry:
    res = subprocess.run(cmd[:1] + ["--json", "hex", "--dry-run"] + cmd[1:], capture_output=True, text=True, stdin=subprocess.DEVNULL)
    try:
        prim = json.loads(res.stdout)["colors"]["primary"]["dark"]["color"]
    except Exception:
        prim = "?"
    print(f"{os.path.basename(img)}\tcoloured={share:.1%}\tsource={colour}\t{scheme}\tprimary={prim}")
    sys.exit(0)

link = f"{HOME}/.cache/hypr-wallpaper-current"            # used by hyprlock
if os.path.lexists(link):
    os.remove(link)
os.symlink(img, link)
with open(f"{HOME}/.cache/hypr-wallpaper", "w") as f:
    f.write(img + "\n")
subprocess.run(cmd, stdin=subprocess.DEVNULL)
# login screen (greetd + Quickshell) can't read ~: copy wallpaper + lock colours to /var/lib/qs-greeter
subprocess.run([f"{HOME}/.config/quickshell/greeter/sync.sh"], stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

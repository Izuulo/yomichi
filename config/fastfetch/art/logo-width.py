#!/usr/bin/env python3
# logo-width.py <png> <height-cells> -> the width in cells that shows <png> at <height-cells> rows with its own
# aspect, in this terminal (same maths as the nvim dashboard's calc_width in plugins/dashboard.lua). A box wider
# than the image leaves it off-centre / a narrower one squeezes it, so the width has to fit exactly.
# Cell size comes from the tty's pixel size (TIOCGWINSZ); falls back to a 9x21 px cell when the terminal
# doesn't report pixels.
import fcntl, struct, sys, termios

png, rows = sys.argv[1], int(sys.argv[2])
with open(png, "rb") as f:
    b = f.read(24)
img_w, img_h = struct.unpack(">II", b[16:24])

cell_w, cell_h = 9.0, 21.0
try:
    with open("/dev/tty", "rb") as tty:
        r, c, xp, yp = struct.unpack("HHHH", fcntl.ioctl(tty, termios.TIOCGWINSZ, b"\0" * 8))
    if r and c and xp and yp:
        cell_w, cell_h = xp / c, yp / r
except OSError:
    pass

print(max(1, round(rows * cell_h / cell_w * img_w / img_h)))

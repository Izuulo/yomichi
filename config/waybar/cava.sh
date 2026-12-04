#!/usr/bin/env bash
# Waybar cava module: a 12-bar spectrum from cava's raw output. Prints nothing (module hides) while silent.
cfg="${XDG_RUNTIME_DIR:-/tmp}/waybar-cava.conf"
cat > "$cfg" <<CFG
[general]
framerate = 30
bars = 12
sleep_timer = 2
[input]
method = pipewire
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 7
bar_delimiter = 59
frame_delimiter = 10
[smoothing]
noise_reduction = 66
CFG
cava -p "$cfg" | awk -F';' -v chars="▁▂▃▄▅▆▇█" '
BEGIN { n = split(chars, c, "") }
{
    out = ""; total = 0
    for (i = 1; i < NF; i++) { v = $i + 0; total += v; out = out c[v + 1] }
    if (total == 0) { if (!silent) { print ""; fflush() } silent = 1; next }
    silent = 0; print out; fflush()
}'

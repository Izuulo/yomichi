#!/usr/bin/env bash
# Waybar cava module: a two-row, 16-level spectrum from cava's raw output (JSON, so the
# two rows can share one label). Prints an empty text (module hides) while silent.
bars="${CAVA_BARS:-32}"
cfg="${XDG_RUNTIME_DIR:-/tmp}/waybar-cava.conf"
cat > "$cfg" <<CFG
[general]
framerate = 60
bars = $bars
sleep_timer = 2
[input]
method = pipewire
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 16
bar_delimiter = 59
frame_delimiter = 10
[smoothing]
monstercat = 1
noise_reduction = 55
CFG
cava -p "$cfg" | awk -F';' -v chars=" ▁▂▃▄▅▆▇█" '
BEGIN { n = split(chars, c, "") }
{
    top = ""; bot = ""; total = 0
    for (i = 1; i < NF; i++) {
        v = $i + 0; if (v > 16) v = 16; total += v
        b = (v > 8 ? 8 : v); t = (v > 8 ? v - 8 : 0)
        bot = bot c[b + 1]; top = top c[t + 1]
    }
    if (total == 0) { if (!silent) { print "{\"text\":\"\"}"; fflush() } silent = 1; next }
    silent = 0
    printf "{\"text\":\"<span line_height=\\\"0.9\\\">%s\\n%s</span>\"}\n", top, bot; fflush()
}'

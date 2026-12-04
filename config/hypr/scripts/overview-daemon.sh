#!/usr/bin/env bash
# Start the Mission Control daemon with the GBM shim (see ~/.config/quickshell/overview/gbm-shim/shim.c).
# Without it, window captures fail on NVIDIA and the overview shows app icons.
src=~/.config/quickshell/overview/gbm-shim/shim.c
lib=~/.cache/qs-gbm-shim.so
if [ ! -f "$lib" ] || [ "$src" -nt "$lib" ]; then
  gcc -O2 -shared -fPIC -o "$lib" "$src" 2>/dev/null || lib=""
fi
if [ -n "$lib" ]; then
  LD_PRELOAD="$lib" exec qs -c overview -d
else
  QS_DISABLE_DMABUF=1 exec qs -c overview -d   # fallback: works, but slow (CPU copies)
fi

#!/usr/bin/env bash
# Spotlight's file index of $HOME -> ~/.cache/spotlight/home.db (run by spotlight-index.timer).
# The system plocate db skips /home entirely: the btrfs @home subvolume counts as a bind mount.
set -euo pipefail
out="$HOME/.cache/spotlight/home.db"
mkdir -p "${out%/*}"
nice -n 19 ionice -c 3 updatedb -l 0 -U "$HOME" -o "$out.tmp" \
  -n ".git .hg .svn node_modules target .cache .cargo .rustup .npm __pycache__ .venv venv Steam compatdata .wine"
mv -f "$out.tmp" "$out"

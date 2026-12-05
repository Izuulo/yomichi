#!/usr/bin/env bash
# Spotlight's file index of $HOME -> ~/.cache/spotlight/home.db (run by spotlight-index.timer).
# The system plocate db skips /home entirely: the btrfs @home subvolume counts as a bind mount.
# Like Spotlight skipping ~/Library: index the visible folders plus ~/.config, not the other
# hidden top-level dirs (.local, .var, tool caches: ~1.4M entries of app internals) or
# config-backup-* copies. Without this a common word has thousands of matches and the
# file you want falls outside plocate's result limit.
set -euo pipefail
out="$HOME/.cache/spotlight/home.db"
mkdir -p "${out%/*}"
prune=()
for d in "$HOME"/.[!.]* "$HOME"/config-backup-*; do
    [ -d "$d" ] && [ ! -L "$d" ] && [ "$d" != "$HOME/.config" ] && prune+=(--add-single-prunepath "$d")   # one flag per path: -e splits on spaces
done
nice -n 19 ionice -c 3 updatedb -l 0 -U "$HOME" -o "$out.tmp" "${prune[@]}" \
  -n ".git .hg .svn node_modules target .cache .cargo .rustup .npm __pycache__ .venv venv Steam compatdata .wine"
mv -f "$out.tmp" "$out"

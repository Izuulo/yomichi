#!/usr/bin/env bash
# Tell every running Neovim to re-read lua/matugen_colors.lua (matugen post_hook).
for s in "${XDG_RUNTIME_DIR:-/run/user/$UID}"/nvim.*.0; do
    [ -S "$s" ] && timeout 2 nvim --server "$s" --remote-expr 'luaeval("MatugenReload() and 1 or 1")' >/dev/null 2>&1 &
done
wait

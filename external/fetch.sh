#!/usr/bin/env bash
# Clone (or update) the upstream forks into external/. They keep their own git, so upstream can be pulled.
set -euo pipefail
X=$(cd "$(dirname "$0")" && pwd)
get() {  # get <dir> <url> <branch>
  if [ -d "$X/$1/.git" ]; then git -C "$X/$1" fetch -q origin && echo "  $1: fetched (on $(git -C "$X/$1" branch --show-current))"
  else git clone -q -b "$3" "$2" "$X/$1" && echo "  $1: cloned $3"; fi
}
get skwd-wall https://github.com/Izuulo/skwd-wall-minimal.git custom
get luciole   https://github.com/noctalia-dev/luciole.git     main
if ! git -C "$X/luciole" rev-parse -q --verify kitty-glass >/dev/null; then
  git -C "$X/luciole" switch -q -c kitty-glass
  git -C "$X/luciole" apply "$X/../patches/luciole-kitty-glass.patch" && git -C "$X/luciole" commit -qam "kitty-glass patch"
fi
echo "  luciole: build with its README (meson), then copy the binary to ~/.local/bin/luciole"

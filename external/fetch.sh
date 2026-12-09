#!/usr/bin/env bash
# Clone (or update) the upstream forks into external/. They keep their own git, so upstream can be pulled.
set -euo pipefail
X=$(cd "$(dirname "$0")" && pwd)
get() {  # get <dir> <url> <branch>
  if [ -d "$X/$1/.git" ]; then
    local cur remote
    cur=$(git -C "$X/$1" branch --show-current)
    remote=$(git -C "$X/$1" config --get "branch.$cur.remote" 2>/dev/null || true)  # the branch's own remote
    git -C "$X/$1" fetch -q --tags "${remote:-origin}" && echo "  $1: fetched ${remote:-origin} (on ${cur:-detached HEAD})"
  else git clone -q -b "$3" "$2" "$X/$1" && echo "  $1: cloned $3"; fi
}
get luciole   https://github.com/noctalia-dev/luciole.git     main
get caelestia https://github.com/Izuulo/caelestia.git          main   # our Caelestia shell + hooks (dots install caelestia also clones it)
# The kitty-glass patch only applies on the v1.0.0 tag, so the branch is cut from there, not from main's tip.
if ! git -C "$X/luciole" rev-parse -q --verify kitty-glass >/dev/null; then
  prev=$(git -C "$X/luciole" branch --show-current)
  git -C "$X/luciole" fetch -q --tags origin
  if git -C "$X/luciole" switch -q -c kitty-glass v1.0.0 \
     && git -C "$X/luciole" apply "$X/../patches/luciole-kitty-glass.patch" \
     && git -C "$X/luciole" commit -qam "kitty-glass patch"; then
    echo "  luciole: created kitty-glass from v1.0.0 with the patch applied"
  else
    # don't leave an unpatched kitty-glass behind (later runs would skip it)
    git -C "$X/luciole" reset -q --hard 2>/dev/null || true
    git -C "$X/luciole" switch -q "${prev:-main}" 2>/dev/null || true
    git -C "$X/luciole" branch -q -D kitty-glass 2>/dev/null || true
    echo "  luciole: creating kitty-glass from v1.0.0 with patches/luciole-kitty-glass.patch FAILED (patch no longer applies?)" >&2
    exit 1
  fi
fi
echo "  luciole: build with its README (meson), then copy the binary to ~/.local/bin/luciole"

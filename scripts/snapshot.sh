#!/usr/bin/env bash
# Copy into the repo what isn't live-linked: package lists, udev rules, new wallpapers, and files apps rewrite
# in place (mimeapps.list, systemsettingsrc, systemd units). Claude's notes and the setup changelog go to the
# private repo (private/, see CLAUDE.md) when it is cloned here; commit that one separately.
set -euo pipefail
cd "$(dirname "$0")/.."
pacman -Qqen > packages/pacman.txt
pacman -Qqem > packages/aur.txt
flatpak list --app --columns=application > packages/flatpak.txt 2>/dev/null || true
if [ -d private/.git ]; then
  rsync -a --delete ~/.claude/projects/"${HOME//\//-}"/memory/ private/docs/notes/
  cp ~/hyprland-setup-notes.md private/docs/ 2>/dev/null || true
fi
cp /etc/udev/rules.d/70-mchose.rules /etc/udev/rules.d/70-wooting.rules system/udev/
# wallhaven.cc images are other artists' work: link them in SOURCES.md instead of shipping them
rsync -a --exclude 'wallhaven-*' --exclude SOURCES.md ~/Pictures/Wallpapers/ wallpapers/
{
  printf '# Wallpaper sources\n\nThe wallpapers in this folder ship with the repo. These are from [wallhaven.cc](https://wallhaven.cc) and\n'
  printf 'belong to their artists, so they are linked, not included. Download the ones you like into `~/Pictures/Wallpapers`.\n\n'
  for f in ~/Pictures/Wallpapers/wallhaven-*; do
    [ -e "$f" ] || continue
    id=$(basename "$f"); id=${id#wallhaven-}; id=${id%%.*}
    printf -- '- [%s](https://wallhaven.cc/w/%s)\n' "$id" "$id"
  done
} > wallpapers/SOURCES.md
cp ~/.config/mimeapps.list config/
cp ~/.config/systemsettingsrc themes/kde/
cp ~/.config/systemd/user/skwd-daemon.service.d/override.conf systemd/skwd-daemon.service.d/
cp ~/.config/systemd/user/{skwd-wallfx.service,skwd-ollama-burst.socket,skwd-ollama-burst.service,spotlight-index.service,spotlight-index.timer} systemd/
./install.sh --check || echo "(re-link the ones above with ./install.sh <component>)"
# committed history plus the uncommitted changes (gitleaks dir would also flag gitignored machine-local keys and build output)
if command -v gitleaks >/dev/null; then
  { gitleaks git --redact --no-banner && gitleaks git --pre-commit --redact --no-banner; } || { echo "snapshot: gitleaks found secrets above; do not commit until they are removed or ignored" >&2; exit 1; }
else
  echo "snapshot: WARNING gitleaks is not installed, the secret scan was skipped (pacman -S gitleaks)" >&2
fi
git status --short

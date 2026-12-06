#!/usr/bin/env bash
# Copy into the repo what isn't live-linked: package lists, Claude's notes, udev rules, setup notes,
# new wallpapers, and files apps rewrite in place (mimeapps.list, systemsettingsrc, systemd units).
set -euo pipefail
cd "$(dirname "$0")/.."
pacman -Qqen > packages/pacman.txt
pacman -Qqem > packages/aur.txt
flatpak list --app --columns=application > packages/flatpak.txt 2>/dev/null || true
rsync -a --delete ~/.claude/projects/-home-user/memory/ docs/notes/
cp ~/hyprland-setup-notes.md docs/ 2>/dev/null || true
cp /etc/udev/rules.d/70-mchose.rules /etc/udev/rules.d/70-wooting.rules system/udev/
rsync -a ~/Pictures/Wallpapers/ wallpapers/
cp ~/.config/mimeapps.list config/
cp ~/.config/systemsettingsrc themes/kde/
cp ~/.config/systemd/user/skwd-daemon.service.d/override.conf systemd/skwd-daemon.service.d/
cp ~/.config/systemd/user/{skwd-wallfx.service,spotlight-index.service,spotlight-index.timer} systemd/
./install.sh --check || echo "(re-link the ones above with ./install.sh <component>)"
# committed history plus the uncommitted changes (gitleaks dir would also flag gitignored machine-local keys and build output)
if command -v gitleaks >/dev/null; then
  { gitleaks git --redact --no-banner && gitleaks git --pre-commit --redact --no-banner; } || { echo "snapshot: gitleaks found secrets above; do not commit until they are removed or ignored" >&2; exit 1; }
else
  echo "snapshot: WARNING gitleaks is not installed, the secret scan was skipped (pacman -S gitleaks)" >&2
fi
git status --short

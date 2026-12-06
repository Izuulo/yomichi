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
git status --short

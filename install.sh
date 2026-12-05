#!/usr/bin/env bash
# Deploy this repo onto a (new) machine. Anything it would overwrite is moved to ~/.dotfiles-backup/<timestamp>/ first.
# Root-level bits (SDDM theme, udev rules) are only printed, never run.
set -euo pipefail
cd "$(dirname "$0")"
BK=~/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)

put() {  # put <src in repo> <dest>
  local src=$1 dest=$2
  if [ -e "$dest" ] || [ -L "$dest" ]; then mkdir -p "$BK/$(dirname "${dest#$HOME/}")"; mv "$dest" "$BK/${dest#$HOME/}"; fi
  mkdir -p "$(dirname "$dest")"
  cp -a "$src" "$dest"
  echo "  $dest"
}

echo "config -> ~/.config"
for d in config/*; do put "$d" ~/.config/"$(basename "$d")"; done
echo "Spotlight (own repo): git clone https://github.com/Izuulo/spotlight ~/Documents/projects/spotlight"
[ -d ~/Documents/projects/spotlight ] && [ ! -e ~/.config/quickshell/spotlight ] && ln -s ~/Documents/projects/spotlight ~/.config/quickshell/spotlight && echo "  ~/.config/quickshell/spotlight -> ~/Documents/projects/spotlight"
echo "skwd-daemon drop-in (UI from the fork; clone it first:"
echo "  git clone -b custom https://github.com/Izuulo/skwd-wall-minimal ~/Documents/projects/skwd-wall-minimal)"
put systemd/skwd-daemon.service.d ~/.config/systemd/user/skwd-daemon.service.d
put systemd/skwd-wallfx.service ~/.config/systemd/user/skwd-wallfx.service
put systemd/spotlight-index.service ~/.config/systemd/user/spotlight-index.service
put systemd/spotlight-index.timer ~/.config/systemd/user/spotlight-index.timer
echo "  then: ~/Documents/projects/skwd-wall-minimal/wallfx/wallfx install && systemctl --user enable --now skwd-wallfx"
echo "  then: systemctl --user enable --now spotlight-index.timer   # Spotlight file search"
echo "home"
put local/share/applications/nvim.desktop ~/.local/share/applications/nvim.desktop
put home/.Xresources ~/.Xresources
put home/.icons/default ~/.icons/default
put home/.icons/WhiteSur-cursors ~/.icons/WhiteSur-cursors
gsettings set org.gnome.desktop.interface icon-theme WhiteSur-dark 2>/dev/null || true
echo "  icons: install WhiteSur-icon-theme (github.com/vinceliuice/WhiteSur-icon-theme) into ~/.local/share/icons"
echo "scripts -> ~/.local/bin"
for f in bin/*; do put "$f" ~/.local/bin/"$(basename "$f")"; done
echo "wallpapers"
put wallpapers ~/Pictures/Wallpapers
mkdir -p ~/Pictures/login-choices && put system/sddm/fuji-dusk ~/Pictures/login-choices/fuji-dusk

[ -d "$BK" ] && echo "backups of replaced files: $BK"
cat <<EOF

Root steps (run yourself; review first):
  sudo cp system/udev/*.rules /etc/udev/rules.d/ && sudo udevadm control --reload
  pkexec env HOME=$HOME bash ~/.config/quickshell/greeter/install.sh $USER && ~/.config/quickshell/greeter/sync.sh   # login screen (greetd + Quickshell greeter)
  # old SDDM login: sudo cp -r system/sddm/fuji-dusk /usr/share/sddm/themes/ ; see system/sddm/switch-to-sddm.sh
Then read README.md step 5 (monitors, API keys).
EOF

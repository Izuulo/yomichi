#!/usr/bin/env bash
# Copy the live setup INTO this repo (run before committing). install.sh does the reverse on a new machine.
set -euo pipefail
cd "$(dirname "$0")"
R="rsync -a --delete --exclude=.git --exclude=backups --exclude=*.pre-* --exclude=*.bak* --exclude=.claude --exclude=/spotlight --exclude=/menubar"  # spotlight, menubar = own repos (docs/apps.md)

# ~/.config apps (the Hyprland desktop + its tools)
CONFIGS=(hypr quickshell waybar kitty nvim matugen mako rofi fuzzel cava fastfetch ghostty fish luciole xdg-desktop-portal
         gtk-3.0 gtk-4.0 qt6ct Kvantum brave-theme yazi btop skwd skwd-wall spicetify xsettingsd environment.d)
mkdir -p config
for c in "${CONFIGS[@]}"; do [ -e ~/.config/$c ] && $R ~/.config/$c/ config/$c/; done
cp ~/.config/starship.toml config/
# KittyGlass look for Dolphin + System Settings (Kvantum theme is in config/Kvantum).
# dolphinrc itself isn't synced (full of state): it needs [UiSettings] ColorScheme=KittyGlass and [KDE] widgetStyle=kvantum.
mkdir -p config/kde
cp ~/.local/share/color-schemes/KittyGlass.colors ~/.config/systemsettingsrc config/kde/
# Default apps (folders -> Luciole) and the FileManager1 override that beats Dolphin's
cp ~/.config/mimeapps.list config/
mkdir -p local/share/dbus-1/services
cp ~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service local/share/dbus-1/services/
# nvim = default text editor: Terminal=false launcher that runs kitty (GLib finds no terminal for the stock Terminal=true one)
mkdir -p local/share/applications && cp ~/.local/share/applications/nvim.desktop local/share/applications/

# skwd-daemon drop-in: run the skwd-wall UI from the fork in ~/Documents/projects/skwd-wall-minimal
# (kept out of config/ so install.sh doesn't replace all of ~/.config/systemd)
mkdir -p systemd/skwd-daemon.service.d
cp ~/.config/systemd/user/skwd-daemon.service.d/override.conf systemd/skwd-daemon.service.d/
# wallfx: wallpaper transitions (outline / pixel colonies), from the fork's wallfx/
cp ~/.config/systemd/user/skwd-wallfx.service systemd/
# Spotlight file index (quickshell/spotlight/scripts/index-home.sh)
cp ~/.config/systemd/user/spotlight-index.service ~/.config/systemd/user/spotlight-index.timer systemd/

# strip secrets from copied configs (fill them back in by hand on the new machine)
if [ -f config/skwd-wall/config.json ]; then
  jq '.wallhaven.apiKey = "" | .steam.apiKey = ""' config/skwd-wall/config.json > config/skwd-wall/config.json.tmp \
    && mv config/skwd-wall/config.json.tmp config/skwd-wall/config.json
fi

# home dotfiles
mkdir -p home/.icons/default
cp ~/.Xresources home/ 2>/dev/null || true
cp ~/.icons/default/index.theme home/.icons/default/
$R ~/.icons/WhiteSur-cursors/ home/.icons/WhiteSur-cursors/

# own scripts in ~/.local/bin (text only, no downloaded binaries)
mkdir -p bin
for f in fuzzel-toggle finals-launch fleasion-launch palesp-launch anime-picker termfx theme-mode; do
  [ -f ~/.local/bin/$f ] && cp ~/.local/bin/$f bin/
done
ln -sfn theme-mode bin/tm

# wallpapers + SDDM login theme
$R ~/Pictures/Wallpapers/ wallpapers/
mkdir -p system/sddm
$R ~/Pictures/login-choices/fuji-dusk/ system/sddm/fuji-dusk/
cp ~/Pictures/login-choices/switch-to-sddm.sh system/sddm/ 2>/dev/null || true
mkdir -p system/udev
cp /etc/udev/rules.d/70-mchose.rules /etc/udev/rules.d/70-wooting.rules system/udev/

# docs: changelog + the setup notes Claude keeps in memory
mkdir -p docs/notes
cp ~/hyprland-setup-notes.md docs/
$R ~/.claude/projects/-home-user/memory/ docs/notes/

# package lists
mkdir -p packages
pacman -Qqen > packages/pacman.txt
pacman -Qqem > packages/aur.txt
flatpak list --app --columns=application > packages/flatpak.txt 2>/dev/null || true
# refuse to finish if anything secret-looking is left
~/.local/bin/gitleaks dir . --no-banner --redact >/dev/null 2>&1 || { echo "gitleaks found a possible secret: run  gitleaks dir . -v  and fix before committing"; exit 1; }
echo "synced. review with: git status && git diff --stat"

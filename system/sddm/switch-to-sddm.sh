#!/bin/bash
set -e
THEME_SRC="$HOME/Pictures/login-choices/fuji-dusk"
# SDDM + Qt6 bits the theme needs
sudo pacman -S --needed --noconfirm sddm qt6-declarative qt6-svg wl-clipboard

# install the theme
sudo rm -rf /usr/share/sddm/themes/fuji-dusk
sudo cp -r "$THEME_SRC" /usr/share/sddm/themes/fuji-dusk

# run the greeter on KWin Wayland (same as the desktop) and pick the theme
sudo mkdir -p /etc/sddm.conf.d
sudo tee /etc/sddm.conf.d/10-fuji-dusk.conf >/dev/null <<'CONF'
[General]
DisplayServer=wayland
GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell

[Wayland]
CompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1

[Theme]
Current=fuji-dusk
CONF

# give the greeter your monitor layout + 360Hz (same trick as plasmalogin)
sudo install -d -o sddm -g sddm /var/lib/sddm/.config
sudo install -o sddm -g sddm -m 644 "$HOME/.config/kwinoutputconfig.json" /var/lib/sddm/.config/kwinoutputconfig.json

sudo systemctl disable plasmalogin.service
sudo systemctl enable sddm.service
echo
echo "Done. SDDM takes over on next reboot."
echo "Undo: sudo systemctl disable sddm && sudo systemctl enable plasmalogin"

#!/bin/bash
# Root installer: switch the login screen from SDDM to greetd + the Quickshell greeter.
#   pkexec env HOME=$HOME bash ~/.config/quickshell/greeter/install.sh <user>
# Undo:  pkexec systemctl disable greetd && pkexec systemctl enable sddm   (then reboot)
set -euo pipefail
U=${1:?usage: install.sh <username>}
SRC=$(dirname "$(readlink -f "$0")")
pacman -S --noconfirm --needed greetd greetd-agreety >/dev/null

install -d -m 755 /etc/greetd/qs-greeter
install -m 644 "$SRC/hyprland.lua" /etc/greetd/qs-greeter/hyprland.lua
install -m 755 "$SRC/session.sh"   /etc/greetd/qs-greeter/session.sh
install -d -m 755 -o "$U" -g "$U" /var/lib/qs-greeter      # QML + wallpaper + colours, refreshed by sync.sh
install -d -m 700 -o greeter -g greeter /var/cache/qs-greeter
usermod -aG video,input greeter

[ -e /etc/greetd/config.toml.orig ] || cp /etc/greetd/config.toml /etc/greetd/config.toml.orig
cat > /etc/greetd/config.toml <<CONF
# Quickshell login screen (source: ~/.config/quickshell/greeter). Original: config.toml.orig
[terminal]
vt = 1

[default_session]
command = "/etc/greetd/qs-greeter/session.sh"
user = "greeter"
CONF

# same keyring unlock as SDDM had (KWallet for Brave, gnome-keyring)
[ -e /etc/pam.d/greetd.orig ] || cp /etc/pam.d/greetd /etc/pam.d/greetd.orig
cat > /etc/pam.d/greetd <<'PAM'
#%PAM-1.0
auth       required     pam_securetty.so
auth       requisite    pam_nologin.so
auth       include      system-local-login
-auth      optional     pam_gnome_keyring.so
-auth      optional     pam_kwallet5.so
account    include      system-local-login
password   include      system-local-login
-password  optional     pam_gnome_keyring.so use_authtok
session    include      system-local-login
-session   optional     pam_gnome_keyring.so auto_start
-session   optional     pam_kwallet5.so auto_start
PAM

systemctl disable sddm.service
systemctl enable greetd.service
echo "greetd enabled; takes effect next boot"

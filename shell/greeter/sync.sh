#!/bin/sh
# Copy the greeter (login screen) + the lock-screen QML it reuses + current wallpaper/colours into
# /var/lib/qs-greeter, where the `greeter` user can read them (it can't read ~). Run after changing the
# lock screen; recolour.py calls it on every wallpaper change. /var/lib/qs-greeter is owned by you, no root.
set -e
D=/var/lib/qs-greeter
[ -w "$D" ] || { echo "sync.sh: $D missing or not writable (run install.sh first)" >&2; exit 1; }
L="$HOME/.config/quickshell/lockscreen"
G="$HOME/.config/quickshell/greeter"
cp -f "$G/user-session.sh" "$D/user-session.sh.tmp" && chmod 755 "$D/user-session.sh.tmp" && mv -f "$D/user-session.sh.tmp" "$D/user-session.sh"
cp -f "$G/shell.qml" "$L/LockSurface.qml" "$L/Cat.qml" "$L/Digit.qml" "$L/MediaCard.qml" "$D/"
sed -i "s/@GREETER_USER@/$(id -un)/" "$D/shell.qml"   # the login screen logs in as whoever runs sync.sh
[ -f "$L/colors.json" ] && cp -f "$L/colors.json" "$D/colors.json"
[ -e "$HOME/.cache/hypr-wallpaper-current" ] && cp -fL "$HOME/.cache/hypr-wallpaper-current" "$D/wallpaper.tmp" && mv -f "$D/wallpaper.tmp" "$D/wallpaper"
chmod -R a+rX "$D"

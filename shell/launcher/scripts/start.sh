#!/bin/sh
# Start the Spotlight daemon with the desktop's icon theme. Qt (QT_QPA_PLATFORMTHEME=kde) has no icon
# theme set here and would fall back to Breeze, so take the GTK one (WhiteSur-dark: the macOS look).
# Pass-through args, e.g. `SPOTLIGHT_NOFOCUS=1 scripts/start.sh` for testing.
theme=$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null | tr -d "'")
[ -n "$theme" ] && [ -z "$QS_ICON_THEME" ] && export QS_ICON_THEME="$theme"
exec qs -c spotlight -d -n "$@"

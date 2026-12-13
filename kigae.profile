# yomichi as it was before tsukiyo: its Hyprland config, shells (menubar, Spotlight, lock screen) and the app
# configs and themes yomichi's matugen recolours, linked over tsukiyo's (the base). Switching back to tsukiyo puts
# tsukiyo's links back. Left shared on purpose: the login greeter (system-wide), Mission Control
# (~/.config/quickshell/overview, the same link in both) and the menubar link (only yomichi starts it), the
# wallpaper system (skwd-daemon, skwd-wall's config and wallfx are user services that outlive a Hyprland restart),
# environment.d (read at login), ~/.local/bin and the Caelestia files tsukiyo keeps in ~/.config/caelestia.
name=yomichi
requires=qs mako awww-daemon hypridle matugen
ready=^menubar$
# Not a Wayland client, so it outlives Hyprland: it would recolour tsukiyo's apps with yomichi's palette
stop=hypr/scripts/skwd-colors.py
# the shells
.config/quickshell/spotlight   shell/launcher
.config/quickshell/lockscreen  shell/lockscreen
# themes yomichi's matugen writes into
.config/matugen                themes/matugen
.config/Kvantum                themes/Kvantum
.config/brave-theme            themes/brave-theme
# app configs
.config/btop                   config/btop
.config/cava                   config/cava
.config/fastfetch              config/fastfetch
.config/fetch                  config/fetch
.config/fish                   config/fish
.config/ghostty                config/ghostty
.config/gtk-3.0                config/gtk-3.0
.config/gtk-4.0                config/gtk-4.0
.config/kitty                  config/kitty
.config/luciole                config/luciole
.config/nvim                   config/nvim
.config/qt6ct                  config/qt6ct
.config/spicetify              config/spicetify
.config/yazi                   config/yazi
# Hyprland last (dots links it last anyway: Hyprland reloads on every change it sees there)
.config/hypr                   config/hypr

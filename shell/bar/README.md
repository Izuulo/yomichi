# menubar

A Quickshell top bar that replaces waybar, with Plasma-style dropdowns under every pill.
Part of the Hyprland desktop in [Izuulo/yoru-shell](https://github.com/Izuulo/yoru-shell) (`docs/STATE.md` there).

## Using it
- **Click a pill** to drop its panel down under it. Click another pill to move the panel there. Click outside it, press Esc
  or click the same pill again to close it.
- **Desktops:** click a dot to switch, scroll to step through, and right-click for the Desktops panel (windows,
  Linked switch, add/remove desktop, Mission Control). 󰌺 means the monitors are unlinked; click it to relink.
- **Volume:** scroll for ±5%, right- or middle-click to mute. **Now playing:** middle-click play/pause, scroll for next/previous.
- **Bluetooth:** right-click turns it on or off. **Bell:** right-click toggles Do Not Disturb.
- **Tray:** click opens the app, right-click shows its menu (with "Hide icon"). Hidden icons are behind ⌃.

| pill | panel |
|---|---|
| desktops | windows per desktop, Linked, +/− desktop, Mission Control |
| cpu / memory / gpu | usage, temperatures, per-core, top processes (End kills one), VRAM, power, fan |
| now playing, visualizer | art, seek, controls, player switcher |
| tray | the app's menu, submenus unfold inline |
| network | Wi-Fi switch, networks + password, details, speed, `nmtui` |
| volume | outputs, inputs, per-app volume |
| bluetooth | power, devices with battery, scan and pair |
| notifications | history, Do Not Disturb, clear |
| display | DDC/CI brightness per monitor, theme mode |
| clock | month calendar with week numbers |
| power (off by default) | lock, sleep, log out, restart, shut down (these three need a second click), power profile |

## Settings
Type **bar settings** in Spotlight. The face grows to 70% of the screen and shows the chosen monitor's wallpaper with
its bar on top. Drag pills along the bar to reorder them (the half you drop on picks the side), drag them down to the
shelf to remove them, and drag shelf pills up to add them. The monitor cards on the right pick which monitor you are
editing and turn its bar on or off; every monitor has its own layout. The same column switches whether menubar or mako
shows notifications. Settings
live in `~/.config/menubar/settings.json`, which you can edit by hand; it reloads live, and a broken edit keeps the last
good settings.

## Running
`~/.config/quickshell/menubar` is a symlink to this folder. Hyprland runs `scripts/bar.sh start` at login. Text uses Spotlight's font (Settings → Appearance → Fonts); icons fall back to JetBrainsMono Nerd Font Propo through `fonts/fonts.conf`, which bar.sh passes as `FONTCONFIG_FILE` so the rest of the system is untouched.
- `scripts/bar.sh use menubar` switches to it now and keeps it after a restart. `scripts/bar.sh use waybar` switches back.
- `scripts/bar.sh restart` restarts the bar (Ctrl+Super+R). If menubar doesn't come up, waybar starts instead.
- IPC: `qs -c menubar ipc call menubar open <module>` | `toggle <module>` | `openWith tray <item id>` | `close` | `refresh` | `state`.

## Layout
- `shell.qml` holds one bar and one dropdown window per monitor.
- `services/` are singletons for data (Config, Hypr, Sys, Media, Audio, Net, Bt, Notifs, Display, Power, Cava, Ui).
- `core/` holds the shared widgets. Panels load dynamically, so their helpers have to live here.
- `modules/<id>/Pill.qml` and `Panel.qml`. `lib/modules.js` is the registry and `lib/settings.js` handles settings.
- `spotlight-plugin/` is the Bar Settings face. Spotlight sees it through the symlink `spotlight/plugins/menubar`, which
  `.git/info/exclude` keeps out of git there.
- The design is in `docs/superpowers/specs/2026-12-05-menubar-design.md`.

## Testing
- Run the unit tests with `node --test tests/`.
- `tests/dev.sh 20` runs a second copy on the LG with no exclusive zone or focus grab and scratch settings. Then use
  `qs -p . ipc call menubar open cpu` and `grim -g "2560,34 1440x700" shot.png`.

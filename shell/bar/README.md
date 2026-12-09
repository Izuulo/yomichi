# menubar

A Quickshell top bar that replaces waybar, with Plasma-style dropdowns under every pill.
Part of the Hyprland desktop in [Izuulo/yomichi](https://github.com/Izuulo/yomichi).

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
Type **bar settings** in Spotlight and press Enter (or run `scripts/bar.sh edit`). Every monitor's bar starts to
wiggle and a panel opens in the middle of the screen. Drag pills along a bar to reorder them (past the middle they join
the other side), drag them onto the other monitor's bar, press – or drag them onto the panel to remove them, and press
+ or drag a panel row onto a bar to add one. A monitor without a bar shows an empty strip: drop a pill there to give it
a bar. While editing, spacers show as gray bars and modules with nothing to show right now (nothing playing, an
empty tray) as gray chips, so they can be moved or removed too. Ctrl+Z undoes, Esc / Done / a click on the desktop leaves. The panel also switches whether pills wiggle and whether menubar or mako shows
notifications. Settings live in `~/.config/menubar/settings.json`, which you can edit by hand; it reloads live, and a
broken edit keeps the last good settings.

## Running
`~/.config/quickshell/menubar` is a symlink to this folder. Hyprland runs `scripts/bar.sh start` at login. Text uses Spotlight's font (Settings → Appearance → Fonts); icons fall back to JetBrainsMono Nerd Font Propo through `fonts/fonts.conf`, which bar.sh passes as `FONTCONFIG_FILE` so the rest of the system is untouched.
- `scripts/bar.sh use menubar` switches to it now and keeps it after a restart. `scripts/bar.sh use waybar` switches back.
- `scripts/bar.sh restart` restarts the bar (Ctrl+Super+R). If menubar doesn't come up, waybar starts instead.
- IPC: `qs -c menubar ipc call menubar open <module>` | `toggle <module>` | `openWith tray <item id>` | `close` | `refresh` | `state` | `edit` | `done`.

## Layout
- `shell.qml` holds one bar and one dropdown window per monitor.
- `services/` are singletons for data (Config, Hypr, Sys, Media, Audio, Net, Bt, Notifs, Display, Power, Cava, Ui).
- `core/` holds the shared widgets. Panels load dynamically, so their helpers have to live here.
- `modules/<id>/Pill.qml` and `Panel.qml`. `lib/modules.js` is the registry and `lib/settings.js` handles settings.
- `spotlight-plugin/` is the "Edit Bar" Spotlight result (a Provider). Spotlight sees it through the symlink `spotlight/plugins/menubar`. Edit mode itself is `services/Edit.qml`, `core/EditOverlay.qml`, `core/EditPanel.qml` (with `ModuleList.qml` / `EditSettings.qml`) and `lib/edit.js`.

## Testing
- Run the unit tests with `node --test tests/`.
- `tests/dev.sh 20` runs a second copy on the LG with no exclusive zone or focus grab and scratch settings. Then use
  `qs -p . ipc call menubar open cpu` and `grim -g "2560,34 1440x700" shot.png`.

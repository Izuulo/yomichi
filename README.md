<div align="center">

# yomichi 夜道

**A Hyprland desktop, its shell built by hand.** yomichi's own Quickshell pieces are a menubar whose pills drop
into panels, a Spotlight that searches everything and unfolds into full-size faces, Mission Control, and a lock screen
that is also the login screen. Around them sit configs and themes for well-known apps and two forks, and one wallpaper
recolours all of it.

[![CachyOS](https://img.shields.io/badge/CachyOS%20%2F%20Arch-1793D1?style=for-the-badge&logo=archlinux&logoColor=white)](https://cachyos.org)
[![Hyprland](https://img.shields.io/badge/Hyprland_0.57+-58E1FF?style=for-the-badge&logo=hyprland&logoColor=black)](https://hypr.land)
[![Quickshell](https://img.shields.io/badge/Quickshell-2F4F6F?style=for-the-badge)](https://quickshell.org)
[![MIT](https://img.shields.io/badge/License-MIT-A42E2B?style=for-the-badge)](LICENSE)
[![Stars](https://img.shields.io/github/stars/Izuulo/yomichi?style=for-the-badge&logo=github&color=E3B341&labelColor=24292F)](https://github.com/Izuulo/yomichi/stargazers)
[![Last commit](https://img.shields.io/github/last-commit/Izuulo/yomichi?style=for-the-badge&logo=git&color=3FB950&labelColor=24292F)](https://github.com/Izuulo/yomichi/commits/main)

<sub>Screenshots and a tour are coming once the last pieces settle. Until then, the words below have to do.</sub>

[The pieces](#the-pieces) · [One wallpaper, every colour](#one-wallpaper-every-colour) · [Install](#install) · [Update](#update) · [Keys](#keys) · [Licence](#licence) · [Credits](#credits)

</div>

## The pieces

**Menubar.** A Quickshell top bar with Plasma-style dropdowns under every pill. Click a pill and its panel drops
down beneath it; click another and the panel moves there. Desktops, CPU, memory and GPU with top processes, now playing
with a visualizer, the system tray with inline submenus, Wi-Fi, per-app volume, Bluetooth with battery levels,
notification history with Do Not Disturb, DDC/CI brightness per monitor and a calendar. Every monitor has its own
layout, edited by dragging pills along a live preview of that monitor. [More](shell/bar/README.md)

**Spotlight.** Tap <kbd>Super</kbd> and type. Apps, windows, actions, files and the web come back at once, and a
prefix narrows it to one: `=` is a calculator, `@` open windows, `>` desktop actions, `/` files, `!` the web.
Results preview on the right, and some open into **faces** that take over the window: Settings, the bar editor,
a Pokémon party that walks along the bottom of your screen, a manga and anime library. <kbd>Ctrl</kbd> <kbd>/</kbd>
opens the guide, every prefix and every Hyprland bind, searchable, read straight from `hyprland.lua`.
[More](shell/launcher/README.md)

**Mission Control.** <kbd>Super</kbd> <kbd>Tab</kbd> spreads every window of every desktop out as live thumbnails.
Drag windows between desktops, add and remove desktops, and on two monitors switch them together or apart.

**Lock and login.** One QML lock screen, a big clock with media controls and a small guard cat under the password box.
greetd runs the same screen at boot, so the login looks like the lock. A watchdog falls back to hyprlock if the
Quickshell lock ever dies, so you are never left at an unlocked desktop.

**Lumen.** A Tauri app for questions: it searches the web and writes a cited answer, in frosted glass that follows
your terminal colours. In Spotlight, `?` and a question answers it in place. [More](apps/lumen/README.md)

**The rest.** kitty, fish and starship, LazyVim, the Luciole file manager, mako, cava with custom shaders, fastfetch,
Brave and Spotify themed to match, and Kvantum glass for the Qt apps that remain.

## One wallpaper, every colour

**Pick a wallpaper and the whole desktop follows.** [matugen](https://github.com/InioX/matugen) builds a palette from
it and rewrites the colours of Hyprland, the menubar, Spotlight, the lock and login screens, kitty, Neovim, mako,
fuzzel, rofi, Luciole, cava, fastfetch, Brave and Spotify. Open apps reload live; nothing restarts.
<kbd>Super</kbd> <kbd>Shift</kbd> <kbd>W</kbd> picks a random wallpaper,
<kbd>Alt</kbd> <kbd>X</kbd> opens the wallpaper picker (`shell/wallpicker`, based on [skwd-wall](https://github.com/liixini/skwd-wall)), and a static
wallpaper fades in by tracing its subject's outline first. <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>T</kbd> swaps the
wallpaper colours for monochrome and back.

## Install

```sh
git clone https://github.com/Izuulo/yomichi.git ~/yomichi   # the scripts and units expect ~/yomichi
cd ~/yomichi
./install.sh all
```

Needs **CachyOS or Arch** and **Hyprland 0.57+**. The live config is `hyprland.lua`, not `hyprland.conf`.

**Packages first.** The lists in `packages/` are a complete machine, so read them before installing all of it:

```sh
sudo pacman -S --needed - < packages/pacman.txt   # drop what you don't need, e.g. NVIDIA
yay -S --needed - < packages/aur.txt
xargs -a packages/flatpak.txt flatpak install -y flathub
```

**What it touches.** `install.sh` symlinks each piece into place (`~/.config/<app>` points into the repo, so an
edit in `~/yomichi` is live), builds Lumen and clones the Luciole fork into `external/`. Anything it replaces is moved to
`~/.yomichi-backup/<time>/` first.

| | |
|---|---|
| `./install.sh all` | everything |
| `./install.sh bar` | one piece: `bar`, `launcher`, `lockscreen`, `greeter`, `overview`, `wallpicker`, `lumen`, `themes`, `config`, `bin`, `home`, `wallpapers`, `external` |
| `./install.sh --list` | the pieces and what each links |
| `./install.sh --check` | links that don't point into the repo |

**What it leaves to you.** The greeter replaces your display manager, so `install.sh` only prints its root step for you
to run. The udev rules in `system/udev/` are not copied. Monitors are set in `config/hypr/hyprland.lua` (`hl.monitor`
lines and `MAIN`/`SIDE`); on a laptop, set `SIDE` to nil. skwd-wall wants API keys:
`cp config/skwd-wall/config.example.json config/skwd-wall/config.json` and fill them in. That file is gitignored.

**First steps.** Log out and back in, then press <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>W</kbd>. The colour files are
generated from the wallpaper and are not in the repo, so a fresh clone has none until you pick one.

**Next to another desktop.** The desktop switcher that used to live here (`dots`) moved to
[kigae](https://github.com/Izuulo/kigae). yomichi is a kigae profile (`kigae.profile`): `kigae add ~/yomichi`, then
`kigae switch yomichi`; <kbd>Super</kbd> <kbd>Ctrl</kbd> <kbd>Alt</kbd> <kbd>T</kbd> switches back to tsukiyo.

## Update

```sh
cd ~/yomichi && git pull
```

Linked files are live, so a pull is the update. A new piece needs `./install.sh <piece>` once. Restart what changed:
<kbd>Ctrl</kbd> <kbd>Super</kbd> <kbd>R</kbd> for the bar, `hyprctl reload` for Hyprland.

## Keys

<kbd>Ctrl</kbd> <kbd>/</kbd> in Spotlight shows all of them, live. The main ones:

| | |
|---|---|
| <kbd>Super</kbd> tap or <kbd>Super</kbd> <kbd>Space</kbd> | Spotlight |
| <kbd>Super</kbd> <kbd>Tab</kbd> | Mission Control |
| <kbd>Super</kbd> <kbd>T</kbd> · <kbd>N</kbd> · <kbd>W</kbd> · <kbd>E</kbd> | kitty · Neovim · browser · files |
| <kbd>Super</kbd> <kbd>Q</kbd> · <kbd>F</kbd> | close · fullscreen |
| <kbd>Super</kbd> <kbd>Alt</kbd> <kbd>Space</kbd> | float |
| <kbd>Ctrl</kbd> <kbd>Super</kbd> <kbd>←</kbd> <kbd>→</kbd> or <kbd>Super</kbd> scroll | switch desktop |
| <kbd>Super</kbd> <kbd>K</kbd> | link or unlink the two monitors' desktops |
| <kbd>Super</kbd> <kbd>M</kbd> · <kbd>A</kbd> | music · cava |
| <kbd>Super</kbd> <kbd>V</kbd> | clipboard |
| <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>S</kbd> · <kbd>A</kbd> | region screenshot · screenshot and annotate |
| <kbd>Super</kbd> <kbd>Shift</kbd> <kbd>W</kbd> · <kbd>T</kbd> | random wallpaper · monochrome theme |
| <kbd>Super</kbd> <kbd>L</kbd> | lock |
| <kbd>Ctrl</kbd> <kbd>Alt</kbd> <kbd>Del</kbd> | power menu |

<details>
<summary><b>What is inside</b></summary>

| Piece | Program | Where |
|---|---|---|
| Bar | Quickshell (`qs -c menubar`) | `shell/bar` |
| Launcher | Quickshell (`qs -c spotlight`) | `shell/launcher` |
| Mission Control | Quickshell (`qs -c overview`) | `shell/overview` |
| Lock screen | Quickshell, hyprlock as fallback | `shell/lockscreen` |
| Login screen | greetd + Quickshell | `shell/greeter` |
| Search app | Lumen (Tauri) | `apps/lumen` |
| Colours | matugen templates, Kvantum and KDE KittyGlass, Brave theme | `themes/` |
| Window manager | Hyprland, Lua config | `config/hypr` |
| Terminal and shell | kitty, fish, starship | `config/kitty`, `config/fish` |
| Editor | LazyVim | `config/nvim` |
| Files | Luciole, with a glass patch | `external/luciole`, `patches/` |
| Wallpapers | wallpicker (based on skwd-wall v1), matugen | `shell/wallpicker`, `wallpapers/` |
| Notifications | mako | `config/mako` |
| Scripts | own helpers for `~/.local/bin` | `bin/` |

</details>

## Licence

**MIT**, see [LICENSE](LICENSE). Use any piece in your own setup, keep the notice.

Some parts carry their own licence: `config/nvim` started from the LazyVim starter (Apache-2.0, its `LICENSE` is
kept), and the Orion cava shaders in `config/cava/shaders` are MIT by rezky_nightky. `shell/wallpicker` is based on skwd-wall (MIT, its `LICENSE` is kept) and its
`wallfx/` is GPL-3.0 (its own `LICENSE`). The fork in `external/` is not part of this repo and keeps its upstream licence.

## Credits

- [Hyprland](https://hypr.land) · [Quickshell](https://quickshell.org): the compositor and the toolkit everything is built on
- [matugen](https://github.com/InioX/matugen): palettes from wallpapers
- [skwd-wall](https://github.com/liixini/skwd-wall) by liixini: the wallpaper picker `shell/wallpicker` is based on
- [Luciole](https://github.com/noctalia-dev/luciole) by noctalia: the file manager
- [pocket-dots](https://github.com/diegoMalagrida/pocket-dots) by diegoMalagrida: the outline-first wallpaper transition is a port of theirs
- [LazyVim](https://github.com/LazyVim/LazyVim) · [Catppuccin](https://catppuccin.com) · [starship](https://starship.rs) · [cava](https://github.com/karlstav/cava)
- Wallpapers from [wallhaven.cc](https://wallhaven.cc) belong to their artists and are linked in
  [wallpapers/SOURCES.md](wallpapers/SOURCES.md), not shipped.

Pokémon is a trademark of Nintendo, Creatures and Game Freak. This project is not affiliated with them.

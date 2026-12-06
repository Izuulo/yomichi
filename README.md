# yoru: Hyprland desktop shell (CachyOS)

The whole desktop in one repo: the Quickshell shell (menubar, Spotlight, lock screen, greeter, Mission Control),
the Lumen search app, themes, and the app configs. The folder is live: `~/.config/<x>` are symlinks into it,
so an edit here changes the running desktop. Agents: start with `CLAUDE.md`, then `docs/STATE.md`.

```
shell/        bar (menubar), launcher (Spotlight), lockscreen, greeter (greetd login), overview (Mission Control)
apps/         lumen (Tauri search app, plugin for Spotlight)
themes/       matugen + templates, Kvantum/KDE KittyGlass, Brave theme
config/       ~/.config/<app>: hypr, kitty, nvim, fish, mako, fuzzel, waybar (fallback), ...
home/         ~/.Xresources, ~/.icons cursor theme
bin/          own scripts from ~/.local/bin
wallpapers/   ~/Pictures/Wallpapers
external/     upstream forks with their own git (skwd-wall, luciole), cloned by external/fetch.sh, gitignored here
system/       SDDM fuji-dusk theme (old), udev rules (MCHOSE keyboard WebHID, Wooting)
packages/     pacman.txt (repo packages), aur.txt, flatpak.txt
docs/         STATE.md (what exists now, start here), hyprland-setup-notes.md (changelog), notes/ (gotchas), apps.md
scripts/      snapshot.sh (copies in what can't be linked)
install.sh    links the components into the live system (backs up anything it replaces)
```

Components (`./install.sh --list`): bar, launcher, lockscreen, greeter, overview, lumen, themes, config, bin, home,
wallpapers, external.

## New machine
1. Install CachyOS (or Arch) and log in once.
2. `git clone https://github.com/Izuulo/yoru-shell.git ~/yoru && cd ~/yoru`
3. Install the packages:
   - repo packages: `sudo pacman -S --needed - < packages/pacman.txt` (drop any the laptop doesn't need, e.g. NVIDIA)
   - AUR: `yay -S --needed - < packages/aur.txt`
   - Flatpak: `xargs -a packages/flatpak.txt flatpak install -y flathub`
   - `sudo pacman -S --needed gitleaks`: the secret scanner behind the pre-commit hook (`.githooks/pre-commit`) and `scripts/snapshot.sh`.
     `./install.sh` enables the hook (`core.hooksPath .githooks`), so commits are scanned on every machine.
4. `./install.sh all`. It links every component into place (and builds Lumen, clones the `external/` forks),
   keeps backups of anything it replaces in `~/.yoru-backup/<time>/`, and prints the root step for the greeter
   for you to run. The udev rules in `system/udev/` are not linked: copy them to `/etc/udev/rules.d/` yourself. One component only: `./install.sh bar`. `./install.sh --check` lists links that don't point into the repo.
5. Machine-specific fixes:
   - Monitors: `hl.monitor` lines and `MAIN`/`SIDE` in `config/hypr/hyprland.lua`. A laptop has one screen (`eDP-1`); set `SIDE` to nil or drop the linked-workspaces block.
   - skwd-wall: `cp config/skwd-wall/config.example.json config/skwd-wall/config.json`, then add your API keys (wallhaven/steam).
     `config.json` is machine-local and gitignored.
   - `shell/overview/shell.qml`: `sideMonitor`.
6. Log out and in, then pick a wallpaper (Super+Shift+W) so matugen generates the colour files. They are gitignored
   (`local-files.txt`), so a fresh clone has none until you do.

## Updating the repo
Edits are live, so there is nothing to sync for linked files. To copy in what isn't linked (package lists, notes,
wallpapers, udev rules, systemd units) and commit:
`scripts/snapshot.sh && git add -A && git commit && git push`

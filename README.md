# dotfiles: Hyprland desktop (CachyOS)

Private backup of the whole desktop setup, so a new machine (laptop) can be set up the same way.

```
config/       ~/.config/<app> for hypr, quickshell, waybar, kitty, nvim, matugen, mako, rofi, fuzzel, cava,
              fastfetch, ghostty, fish, gtk, qt6ct, Kvantum, yazi, btop, skwd, spicetify, starship.toml
home/         ~/.Xresources, ~/.icons/WhiteSur-cursors + default (cursor theme)
bin/          own scripts from ~/.local/bin
wallpapers/   ~/Pictures/Wallpapers
system/       SDDM fuji-dusk theme, udev rules (MCHOSE keyboard WebHID, Wooting)
packages/     pacman.txt (repo packages), aur.txt, flatpak.txt
docs/         STATE.md (what exists now, start here), hyprland-setup-notes.md (changelog), notes/ (gotchas), apps.md
sync.sh       live system -> repo (blanks secrets, runs gitleaks)
install.sh    repo -> new machine (backs up anything it replaces)
```

## New machine
1. Install CachyOS (or Arch) and log in once.
2. `git clone https://github.com/Izuulo/dotfiles.git ~/dotfiles && cd ~/dotfiles`
3. Install the packages:
   - repo packages: `sudo pacman -S --needed - < packages/pacman.txt` (drop any the laptop doesn't need, e.g. NVIDIA)
   - AUR: `yay -S --needed - < packages/aur.txt`
   - Flatpak: `xargs -a packages/flatpak.txt flatpak install -y flathub`
4. `./install.sh`. It copies config/home/bin/wallpapers into place, keeps backups in `~/.dotfiles-backup/<date>/`,
   and prints the root steps (SDDM theme, udev rules) for you to run.
5. Machine-specific fixes:
   - Monitors: `hl.monitor` lines and `MAIN`/`SIDE` in `config/hypr/hyprland.lua`. A laptop has one screen (`eDP-1`); set `SIDE` to nil or drop the linked-workspaces block.
   - API keys blanked by sync.sh: `~/.config/skwd-wall/config.json` (wallhaven/steam).
   - `~/.config/quickshell/overview/shell.qml`: `sideMonitor`.
6. Log out and in, then pick a wallpaper (Super+Shift+W) so matugen generates every colour file.

## Updating the backup
`./sync.sh && git add -A && git commit -m "sync" && git push`

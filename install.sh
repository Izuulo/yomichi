#!/usr/bin/env bash
# Link yomichi into the live system.
#   ./install.sh all | <component>...   link/copy those components (replaced files go to ~/.yomichi-backup/<time>/)
#   ./install.sh --check                list live paths that no longer point into this repo
#   ./install.sh --list                 list components
# Components: bar launcher lockscreen greeter overview wallpicker lumen themes config bin home wallpapers external
# YOMICHI_NO_ACTIONS=1 skips the build/system steps (lumen build, fetching forks, gsettings, rsync of wallpapers).
set -euo pipefail
Y=$(cd "$(dirname "$0")" && pwd)
BK=${YOMICHI_BACKUP:-$HOME/.yomichi-backup/$(date +%Y%m%d-%H%M%S)}
FAILED=0
ORDER="bar launcher lockscreen greeter overview wallpicker lumen themes config bin home wallpapers external"

# component  path-in-repo  path-under-$HOME   (live symlinks: edits in the repo are live)
links() {
  cat <<'EOT'
bar        shell/bar          .config/quickshell/menubar
launcher   shell/launcher     .config/quickshell/spotlight
lockscreen shell/lockscreen   .config/quickshell/lockscreen
greeter    shell/greeter      .config/quickshell/greeter
overview   shell/overview     .config/quickshell/overview
themes     themes/matugen     .config/matugen
themes     themes/Kvantum     .config/Kvantum
themes     themes/brave-theme .config/brave-theme
EOT
  local p
  for p in "$Y"/config/*/; do p=${p%/}; echo "config config/${p##*/} .config/${p##*/}"; done
  for p in "$Y"/bin/*; do echo "bin bin/${p##*/} .local/bin/${p##*/}"; done
}

# component  path-in-repo  path-under-$HOME   (copies: apps rewrite these files in place, or systemd wants real files)
copies() {
  cat <<'EOT'
launcher systemd/spotlight-index.service .config/systemd/user/spotlight-index.service
launcher systemd/spotlight-index.timer   .config/systemd/user/spotlight-index.timer
themes   themes/kde/KittyGlass.colors    .local/share/color-schemes/KittyGlass.colors
themes   themes/kde/systemsettingsrc     .config/systemsettingsrc
config   config/mimeapps.list            .config/mimeapps.list
config   local/share/dbus-1/services/org.freedesktop.FileManager1.service .local/share/dbus-1/services/org.freedesktop.FileManager1.service
config   local/share/applications/nvim.desktop .local/share/applications/nvim.desktop
home     home/.Xresources                .Xresources
home     home/.icons/default             .icons/default
home     home/.icons/WhiteSur-cursors    .icons/WhiteSur-cursors
wallpicker systemd/skwd-daemon.service.d .config/systemd/user/skwd-daemon.service.d
wallpicker systemd/skwd-wallfx.service   .config/systemd/user/skwd-wallfx.service
wallpicker systemd/skwd-ollama-burst.socket .config/systemd/user/skwd-ollama-burst.socket
wallpicker systemd/skwd-ollama-burst.service .config/systemd/user/skwd-ollama-burst.service
EOT
}

backup() {  # move an existing path into $BK, keeping its place under $HOME
  local dest=$1 rel=${1#"$HOME"/}
  [ -e "$dest" ] || [ -L "$dest" ] || return 0
  mkdir -p "$BK/$(dirname "$rel")"
  mv "$dest" "$BK/$rel"
}

keep_local() {  # before a real dir is replaced: copy its machine-local files (local-files.txt) into the repo
  local src=$1 dest=$2 f
  [ -d "$dest" ] && [ ! -L "$dest" ] || return 0
  while read -r f; do
    case $f in "$src"/*) ;; *) continue ;; esac
    if [ ! -e "$Y/$f" ] && [ -e "$dest/${f#"$src"/}" ]; then
      cp -a "$dest/${f#"$src"/}" "$Y/$f"
      echo "  kept local $f"
    fi
  done < <(grep -v '^#' "$Y/local-files.txt" | grep .)
}

link() {
  local src=$1 dest=$HOME/$2
  [ -e "$Y/$src" ] || { echo "  missing in repo: $src" >&2; return 1; }
  if [ "$(readlink "$dest" 2>/dev/null)" = "$Y/$src" ]; then echo "  ok $dest"; return 0; fi
  keep_local "$src" "$dest"
  backup "$dest"
  mkdir -p "$(dirname "$dest")"
  ln -s "$Y/$src" "$dest"
  echo "  $dest -> $Y/$src"
}

copy() {
  local src=$1 dest=$HOME/$2
  [ -e "$Y/$src" ] || { echo "  missing in repo: $src" >&2; return 1; }
  if diff -rq "$Y/$src" "$dest" >/dev/null 2>&1; then echo "  ok $dest"; return 0; fi
  backup "$dest"
  mkdir -p "$(dirname "$dest")"
  cp -a "$Y/$src" "$dest"
  echo "  copied $dest"
}

actions() {  # build/system steps; skipped with YOMICHI_NO_ACTIONS=1
  [ "${YOMICHI_NO_ACTIONS:-0}" = 1 ] && return 0
  case $1 in
    launcher) echo "  then: systemctl --user daemon-reload && systemctl --user enable --now spotlight-index.timer" ;;
    greeter)  echo "  root step (run yourself): pkexec env HOME=$HOME bash $Y/shell/greeter/install.sh $USER && $Y/shell/greeter/sync.sh" ;;
    lumen)    (cd "$Y/apps/lumen" && scripts/lumen-install) ;;
    home)     gsettings set org.gnome.desktop.interface icon-theme WhiteSur-dark 2>/dev/null || true ;;
    wallpapers) mkdir -p "$HOME/Pictures/Wallpapers" && rsync -a "$Y/wallpapers/" "$HOME/Pictures/Wallpapers/" && echo "  wallpapers synced" ;;
    wallpicker) echo "  then: systemctl --user daemon-reload && systemctl --user enable --now skwd-ollama-burst.socket && systemctl --user restart skwd-daemon skwd-wallfx" ;;
    external) "$Y/external/fetch.sh" ;;
  esac
}

install_component() {
  local c=$1 comp src dest
  case " $ORDER " in *" $c "*) ;; *) echo "unknown component: $c (try --list)" >&2; return 1 ;; esac
  echo "$c"
  while read -r comp src dest; do [ "$comp" = "$c" ] && link "$src" "$dest"; done < <(links)
  while read -r comp src dest; do [ "$comp" = "$c" ] && copy "$src" "$dest"; done < <(copies)
  # a failing action is reported and the run goes on; the exit status says it happened (see the end of the script)
  actions "$c" || { echo "  $c: action failed, continuing" >&2; FAILED=1; }
}

check() {  # every link must still point into the repo (apps that save by rename replace a symlink with a file)
  local comp src dest bad=0
  while read -r comp src dest; do
    if [ "$(readlink "$HOME/$dest" 2>/dev/null)" != "$Y/$src" ]; then
      echo "not linked: ~/$dest  (./install.sh $comp)"; bad=1
    fi
  done < <(links)
  [ $bad = 0 ] && echo "all links ok"
  return $bad
}

enable_hooks() {  # the gitleaks pre-commit hook lives in .githooks; a fresh clone needs to be pointed at it
  git -C "$Y" config core.hooksPath .githooks 2>/dev/null || true  # not a git repo (e.g. the test fixture): nothing to do
}

case ${1:-} in
  ""|-h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//' ;;
  --list) echo "$ORDER" | tr ' ' '\n' ;;
  --check) check ;;
  all) enable_hooks; for c in $ORDER; do install_component "$c"; done ;;
  *) enable_hooks; for c in "$@"; do install_component "$c"; done ;;
esac
[ -d "$BK" ] && echo "replaced files were moved to $BK"
exit "$FAILED"

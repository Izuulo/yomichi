#!/usr/bin/env bash
# Tests for install.sh. Runs against a tiny fake repo and a fake $HOME in a temp dir; never touches the real ones.
#   tests/install.test.sh
set -uo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fails=0
ok()   { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else fail "$1"; fi; }

# fake repo: install.sh + local-files.txt from the real one, plus the folders the tables expect
R=$T/repo; H=$T/home
mkdir -p "$R" "$H"
cp "$HERE/install.sh" "$HERE/local-files.txt" "$R/"
mkdir -p "$R"/shell/{bar,launcher,lockscreen,greeter,overview} "$R"/themes/{matugen,Kvantum,brave-theme,kde} \
         "$R"/config/{hypr,kitty} "$R"/bin "$R"/systemd "$R"/local/share/dbus-1/services "$R"/local/share/applications \
         "$R"/home/.icons/{default,WhiteSur-cursors} "$R"/systemd/skwd-daemon.service.d
touch "$R"/shell/bar/shell.qml "$R"/themes/kde/KittyGlass.colors "$R"/themes/kde/systemsettingsrc \
      "$R"/config/mimeapps.list "$R"/config/hypr/hyprland.lua "$R"/bin/theme-mode \
      "$R"/systemd/spotlight-index.service "$R"/systemd/spotlight-index.timer \
      "$R"/local/share/dbus-1/services/org.freedesktop.FileManager1.service "$R"/local/share/applications/nvim.desktop \
      "$R"/home/.Xresources "$R"/systemd/skwd-wallfx.service \
      "$R"/systemd/skwd-ollama-burst.socket "$R"/systemd/skwd-ollama-burst.service
run() { HOME=$H YOMICHI_NO_ACTIONS=1 YOMICHI_BACKUP=$T/backup "$R/install.sh" "$@"; }

# 1. a component becomes a symlink into the repo
run bar >/dev/null
check "bar is linked" '[ "$(readlink "$H/.config/quickshell/menubar")" = "$R/shell/bar" ]'

# 2. an existing real folder is moved to the backup, not deleted
mkdir -p "$H/.config/kitty"; echo old > "$H/.config/kitty/kitty.conf"
run config >/dev/null
check "config/kitty is linked" '[ "$(readlink "$H/.config/kitty")" = "$R/config/kitty" ]'
check "old kitty folder is in the backup" '[ "$(cat "$T/backup/.config/kitty/kitty.conf")" = old ]'
check "config copies mimeapps.list (not a link)" '[ -f "$H/.config/mimeapps.list" ] && [ ! -L "$H/.config/mimeapps.list" ]'

# 3. machine-local files (local-files.txt) are carried into the repo before the live folder is replaced
mkdir -p "$H/.config/quickshell/lockscreen"; echo '{"live":1}' > "$H/.config/quickshell/lockscreen/colors.json"
run lockscreen >/dev/null
check "lockscreen colors.json kept" '[ "$(cat "$R/shell/lockscreen/colors.json")" = "{\"live\":1}" ]'

# 4. running again changes nothing
before=$(ls -R "$T/backup" | wc -l)
run bar config lockscreen >/dev/null
check "second run backs up nothing new" '[ "$(ls -R "$T/backup" | wc -l)" = "$before" ]'

# 4b. a copied file that changed live is backed up before being replaced
echo edited > "$H/.config/mimeapps.list"
run config >/dev/null
check "changed mimeapps.list backed up" '[ "$(cat "$T/backup/.config/mimeapps.list")" = edited ]'

# 5. --check fails while something is unlinked, passes after all
run --check >/dev/null 2>&1; check "--check fails before all" '[ $? = 1 ]'
run all >/dev/null; check "all succeeds" '[ $? = 0 ]'
run --check >/dev/null 2>&1; check "--check passes after all" '[ $? = 0 ]'

# 6. an app replacing a link with a real file is reported
rm "$H/.config/quickshell/overview"; mkdir "$H/.config/quickshell/overview"
out=$(run --check 2>&1); check "--check names the broken link" '[[ $out == *".config/quickshell/overview"* ]]'

# 7. unknown component is an error
run nope >/dev/null 2>&1; check "unknown component fails" '[ $? != 0 ]'

# 8. a failing action is reported, the rest still runs, and the exit status says something failed
mkdir -p "$R/external"; printf '#!/usr/bin/env bash\nexit 1\n' > "$R/external/fetch.sh"; chmod +x "$R/external/fetch.sh"
rm -f "$H/.local/bin/theme-mode"
out=$(HOME=$H YOMICHI_BACKUP=$T/backup2 "$R/install.sh" external bin 2>&1); st=$?
check "failed action: bin still linked" '[ "$(readlink "$H/.local/bin/theme-mode")" = "$R/bin/theme-mode" ]'
check "failed action: reported on stderr" '[[ $out == *"external: action failed, continuing"* ]]'
check "failed action: exit status non-zero" '[ $st != 0 ]'

# 9. installing points a git checkout at .githooks (and a non-git folder is fine, see the runs above)
git init -q "$R"
run bar >/dev/null
check "core.hooksPath set to .githooks" '[ "$(git -C "$R" config core.hooksPath)" = .githooks ]'

echo; [ $fails = 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }

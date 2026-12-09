#!/usr/bin/env bash
# Records Spotlight's `dump` for a fixed list of queries into $1 (a JSON-lines file), to compare before/after a
# refactor of shell.qml. Needs the daemon: qs -c spotlight -d -n. Uses IPC only, so nothing opens on screen.
set -euo pipefail
out=${1:?usage: engine-snapshot.sh <out-file>}
: > "$out"
for q in "" "kit" "fire" "=2+2*3" "@" ">" "/readme" "! rust" "# " ": " "~" "settings" "power" "?" "zzzzqqq"; do
    qs -c spotlight ipc call -- spotlight setText "$q" >/dev/null
    sleep 0.7
    # screen and the bar's `look` vary with the focused monitor and settings; rows/selected/hint/face are the logic
    qs -c spotlight ipc call -- spotlight dump | jq -c --arg q "$q" '{q: $q, face, selected, hint, rows}' >> "$out"
done
qs -c spotlight ipc call -- spotlight setText "" >/dev/null
wc -l "$out"

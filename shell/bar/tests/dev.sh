#!/usr/bin/env bash
# Runs a test instance on the LG (DP-1) next to the real bar for N seconds (default 12):
# no exclusive zone, no focus grab, settings from $MENUBAR_SETTINGS (default: a scratch copy).
# tests/dev.sh 20 &  then  qs -p <repo> ipc call menubar open network ; grim ...
here="$(cd "$(dirname "$0")/.." && pwd)"
export FONTCONFIG_FILE="$here/fonts/fonts.conf" MENUBAR_DEV=1 MENUBAR_MAIN="${MENUBAR_MAIN:-DP-1}"
export MENUBAR_SETTINGS="${MENUBAR_SETTINGS:-${XDG_RUNTIME_DIR:-/tmp}/menubar-test-settings.json}"
exec timeout "${1:-12}" qs -p "$here"

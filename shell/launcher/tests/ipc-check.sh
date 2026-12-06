#!/usr/bin/env bash
# Integration check against the running dev daemon (SPOTLIGHT_NOFOCUS=1 qs -c spotlight -d -n).
# usage: tests/ipc-check.sh "<typed text>" '<jq expression that must be true on dump>'
set -euo pipefail
qs -c spotlight ipc call -- spotlight setText "$1" >/dev/null
sleep "${WAIT:-0.6}"
out=$(qs -c spotlight ipc call -- spotlight dump)
if echo "$out" | jq -e "$2" >/dev/null; then echo "PASS: $1 -> $2"; else echo "FAIL: $1 -> $2"; echo "$out" | jq .; exit 1; fi

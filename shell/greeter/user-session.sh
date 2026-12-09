#!/bin/sh
# The command the login screen hands greetd (sync.sh copies it to /var/lib/qs-greeter). One word on purpose:
# greetd 0.10 joins the command with plain spaces before running it through sh, so a quoted `sh -c '<script>'`
# falls apart (sh runs just "if" and the login dies at once). Runs as you, with $HOME set by greetd.
if [ -x "$HOME/.local/bin/yomichi-session" ]; then exec "$HOME/.local/bin/yomichi-session"; fi
exec start-hyprland

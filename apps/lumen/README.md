# Lumen

A desktop AI search app: ask a question, Lumen searches the web with Perplexity Search and writes a cited answer through the Perplexity Orchestrator (any model your key can call).
It needs one key: a Perplexity API key, saved in the system keyring or set as `PERPLEXITY_API_KEY`.
The window is frosted glass that follows your kitty colours live.

Design: `docs/superpowers/specs/2026-12-04-lumen-design.md`

## Run it

Needs Rust, Node + npm, `cargo install tauri-cli`, and webkit2gtk-4.1.

```bash
scripts/lumen-dev
```

## Install

Builds a release binary and adds Lumen to your app launcher (`~/.local/bin`, `~/.local/share`):

```bash
scripts/lumen-install
```

`scripts/lumen-install --uninstall` removes it. To change the icon, see `docs/icon/nanobanana-prompt.md`, then run `scripts/lumen-icon path/to/icon.png` and install again.

## Glass check

Hyprland blurs anything behind see-through windows, so Lumen only has to be transparent.
Tested on Hyprland with WebKitGTK 2.54: transparent and blurred with no GPU env vars.
If the window turns blank or white on another machine, see the fallbacks in `scripts/lumen-dev`.

## Status

Glass shell, live kitty theme, Perplexity search and answers, history sidebar, settings and stats are in.
Next: the Ctrl+K history palette, a real CSP, and the remaining error lines.

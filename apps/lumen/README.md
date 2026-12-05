# Scout

A desktop AI search app: ask a question, Scout searches the web (Exa) and writes a cited answer (Gemini Flash).
The window is frosted glass that follows your kitty colours live.

Design: `docs/superpowers/specs/2026-12-04-scout-design.md`

## Run it

Needs Rust, Node + npm, `cargo install tauri-cli`, and webkit2gtk-4.1.

```bash
scripts/scout-dev
```

## Glass check

Hyprland blurs anything behind see-through windows, so Scout only has to be transparent.
Tested on Hyprland with WebKitGTK 2.54: transparent and blurred with no GPU env vars.
If the window turns blank or white on another machine, see the fallbacks in `scripts/scout-dev`.

## Status

Glass shell and live kitty theme are in. Search, answers, history, settings and stats come next.

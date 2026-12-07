# wallfx — wallpaper transitions for skwd-wall

Ported from [pocket-dots](https://github.com/diegoMalagrida/pocket-dots) by diegoMalagrida
(`WallpaperFx.qml`, `shaders/wallfx.frag`, `.local/bin/wallfx` @ f1480297). This folder is
**GPL-3.0** (see `LICENSE` here); the rest of skwd-wall stays MIT.

- **perfil**: the wallpaper has a character → a thin line draws its outline, it fills in, the
  rest grows out of it. The character is cut out once per wallpaper with BiRefNet (CUDA).
- **contagio**: anything else → pixel colonies eat through the old wallpaper.

How it fits: `DaemonClient.applyStatic` runs `wallfx apply IMG [OUTPUTS]` instead of calling
the daemon. The helper picks the transition, asks the `skwd-wallfx` Quickshell instance to
play it, and that instance swaps awww underneath (`--transition-type none`), then sends the
usual `wall.apply` to skwd-daemon (matugen, `skwd.wall.applied`). If the instance isn't
running, or a video / WE wallpaper is active, it falls back to a plain daemon apply.

Setup:
    wallfx/wallfx install                 # venv in ~/.local/share/wallfx (onnxruntime-gpu, rembg)
    wallfx/wallfx warm                    # cut out every wallpaper (~0.5 s each on CUDA)
    cp wallfx/skwd-wallfx.service ~/.config/systemd/user/
    systemctl --user enable --now skwd-wallfx

After editing `shaders/wallfx.frag`:
    /usr/lib/qt6/bin/qsb --qt6 -o shaders/wallfx.frag.qsb shaders/wallfx.frag

Off: `"paper": {"wallfx": false}` in `~/.config/skwd-wall/config.json`.
Never outline a wallpaper: add its file name to `~/.config/wallfx/no-outline`.
Debug: `qs -p wallfx/shell.qml ipc call wallfx stats|state|stop`, `tune msPerfil 2500`.

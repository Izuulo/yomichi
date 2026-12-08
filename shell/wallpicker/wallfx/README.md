# wallfx — wallpaper transitions for skwd-wall

Ported from [pocket-dots](https://github.com/diegoMalagrida/pocket-dots) by diegoMalagrida
(`WallpaperFx.qml`, `shaders/wallfx.frag`, `.local/bin/wallfx` @ f1480297). This folder is
**GPL-3.0** (see `LICENSE` here); the rest of skwd-wall stays MIT.

One transition: **perfil**. A thin line draws the new wallpaper's subject, it fills in, and
the rest grows out of it. The subject is cut out once per wallpaper with BiRefNet (CUDA); when
it finds no clear subject, the picture's own strongest light/dark shape is outlined instead,
so every change gets the animation. (pocket-dots' contagion is no longer used.)

Videos: the transition plays on the video's first frame (cached in `~/.cache/wallfx/frames`),
awww holds that frame underneath, then the video goes to skwd-daemon and starts on the same
frame. If a video or Wallpaper Engine scene is on screen when you change, the transition
starts from a screenshot of it, or (windows in the way) from its first frame / preview.

How it fits: `DaemonClient.applyStatic` / `applyVideo` run `wallfx apply FILE [OUTPUTS]` instead
of calling the daemon. The helper makes the maps, asks the `skwd-wallfx` Quickshell instance
(started if it isn't running) to play it, and that instance swaps awww underneath
(`--transition-type none`), then sends the usual `wall.apply` to skwd-daemon (matugen,
`skwd.wall.applied`). Only when the maps can't be made at all (no venv) or awww won't start
does it fall back to a plain daemon apply.

Setup:
    wallfx/wallfx install                 # venv in ~/.local/share/wallfx (onnxruntime-gpu, rembg)
    wallfx/wallfx warm                    # cut out every wallpaper (~0.5 s each on CUDA)
    cp wallfx/skwd-wallfx.service ~/.config/systemd/user/
    systemctl --user enable --now skwd-wallfx

After editing `shaders/wallfx.frag`:
    /usr/lib/qt6/bin/qsb --qt6 -o shaders/wallfx.frag.qsb shaders/wallfx.frag

Off: `"paper": {"wallfx": false}` in `~/.config/skwd-wall/config.json`.
Debug: `qs -p wallfx/shell.qml ipc call wallfx stats|state|stop`, `tune msPerfil 2500`.

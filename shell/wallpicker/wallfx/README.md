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

Crops (Caelestia target): each screen gets its own window on a still, placed on the subject
(the cut-out above) instead of a centred cover crop, so a portrait screen shows the figure of a
landscape picture instead of a strip of background. `wallfx` works the window out per output
(`_crop_rect`) and hands it to the transition (`EXTRA._crops`, the old picture's as `_oldCrops`)
and to Caelestia (`~/.local/state/caelestia/wallpaper/crops.json`, read by its `Wallpaper.qml`),
which draw exactly that rect, so the hand-over shows the same pixels. Videos and Wallpaper Engine
scenes keep the centred crop: their players cover-crop centred and can't be offset. Anything
missing (no map, other picture) falls back to the centred crop.

Windows (Caelestia target): `wallfx apply` first slides every window away (each monitor switches to an empty
workspace; the switch borrows the special workspace's animation, like the picker's HyprWindowHider), plays the
transition on the bare wallpaper, and slides them back when it has played. A detached watcher does the
bringing back and follows the fx instance's phase (`$XDG_RUNTIME_DIR/skwd-wallfx.state`), so a failed or slow
apply can't strand them: a plain change restores at once, a dead apply after 4 s, anything else after 2 min.
By hand: `wallfx windows-show` (the spec is kept in `~/.cache/wallfx/hidden-windows`). Off:
`WALLFX_HIDE_WINDOWS=0`. Nothing is hidden when no window is showing. The yomichi picker keeps its own
`waitForTransition` setting.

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

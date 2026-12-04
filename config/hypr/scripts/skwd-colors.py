#!/usr/bin/env python3
"""Re-colour Hyprland (borders, waybar, fuzzel, mako, hyprlock, kitty) whenever skwd-wall applies a wallpaper.
Listens for skwd-daemon's `skwd.wall.applied` event and runs matugen on the image
(videos: a frame grabbed with ffmpeg; Wallpaper Engine: the workshop preview image)."""
import glob, json, os, socket, subprocess, time

HOME = os.path.expanduser("~")
SOCK = f"/run/user/{os.getuid()}/skwd/daemon.sock"
STATE = f"{HOME}/.cache/hypr-wallpaper"
FRAME = f"{HOME}/.cache/hypr-wallpaper-frame.jpg"
MATUGEN = ["matugen", "-q", "-c", f"{HOME}/.config/matugen/config.toml", "-m", "dark", "image", "--prefer", "saturation"]

def source_image(d):
    kind, path = d.get("type"), d.get("path") or ""
    if kind == "static" and os.path.isfile(path):
        return path
    if kind == "video" and os.path.isfile(path):
        r = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", "1", "-i", path, "-frames:v", "1", FRAME])
        return FRAME if r.returncode == 0 else None
    if kind == "we" and d.get("we_id"):
        hits = glob.glob(f"{HOME}/.local/share/Steam/steamapps/workshop/content/431960/{d['we_id']}/preview.*")
        hits = [h for h in hits if not h.endswith(".gif")] or hits
        return hits[0] if hits else None
    return None

def recolour(d):
    img = source_image(d)
    if not img:
        return
    subprocess.run([f"{HOME}/.config/hypr/scripts/recolour.py", img])

def listen():
    s = socket.socket(socket.AF_UNIX)
    s.connect(SOCK)
    s.sendall((json.dumps({"method": "subscribe", "params": {"events": ["skwd.wall.applied"]}, "id": 1}) + "\n").encode())
    buf = b""
    while True:
        chunk = s.recv(65536)
        if not chunk:
            return
        buf += chunk
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            try:
                msg = json.loads(line)
            except ValueError:
                continue
            if msg.get("event") == "skwd.wall.applied":
                recolour(msg.get("data") or {})

while True:                      # reconnect if skwd-daemon restarts
    try:
        listen()
    except OSError:
        pass
    time.sleep(3)

"""wallfx's Caelestia target: the outline plays over Caelestia, which is switched by its own IPC;
awww is never touched, skwd-daemon only plays videos. Everything outside wallfx is stubbed."""
import importlib.machinery
import importlib.util
import json
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
WALLFX = os.path.join(HERE, "..", "wallfx", "wallfx")


def load():
    loader = importlib.machinery.SourceFileLoader("wallfx_mod", WALLFX)
    spec = importlib.util.spec_from_loader("wallfx_mod", loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


class CaelestiaTarget(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.new = os.path.join(self.tmp.name, "new.png")
        self.old = os.path.join(self.tmp.name, "old.jpg")
        for p in (self.new, self.old):
            open(p, "wb").close()
        self.fx = fx = load()
        self.calls = []
        self.play_ok = True
        self.choice = ("perfil", "/m.png", "/l.png")
        fx.STATE = os.path.join(self.tmp.name, "state")
        fx._monitors = lambda: [{"name": "DP-3"}, {"name": "DP-1"}]
        fx.choose = lambda img, wait=True: self.choice
        fx.colors = lambda img: ("#ff0000", "#ffffff")

        def ipc(*args):
            self.calls.append(("ipc",) + args)
            return type("R", (), {"returncode": 0, "stdout": self.old + "\n"})()
        fx.caelestia_ipc = ipc

        def play(args):
            self.calls.append(("play", args))
            return self.play_ok
        fx._play = play
        fx.daemon_apply = lambda *a, **k: self.calls.append(("daemon",) + a) or True
        fx.daemon_apply_we = lambda we, screens: self.calls.append(("daemon-we", we, screens)) or True
        fx.awww_current = lambda: self.calls.append(("awww",)) or {}
        fx._ensure_awww = lambda: self.calls.append(("awww",)) or True
        fx._clear_covers = lambda *a, **k: self.calls.append(("covers",))
        os.environ["WALLFX_TARGET"] = "caelestia"

    def tearDown(self):
        os.environ.pop("WALLFX_TARGET", None)
        self.tmp.cleanup()

    def kinds(self):
        return [c[0] for c in self.calls]

    def test_target_from_env(self):
        self.assertEqual(self.fx.target(), "caelestia")
        os.environ["WALLFX_TARGET"] = "skwd"
        self.assertEqual(self.fx.target(), "skwd")

    def test_picture_plays_over_caelestia(self):
        self.assertEqual(self.fx.apply(self.new, [], {}), 0)
        self.assertEqual(self.kinds(), ["ipc", "play"])         # get, then play; no set, awww or daemon
        args = self.calls[1][1]
        self.assertEqual(args[0], os.path.realpath(self.new))
        self.assertEqual(json.loads(args[6]), {"DP-3": self.old, "DP-1": self.old})
        self.assertEqual(args[7], "")                           # every screen
        self.assertEqual(json.loads(args[8]), {"_target": "caelestia"})

    def test_no_maps_is_a_plain_set(self):
        self.choice = None
        self.assertEqual(self.fx.apply(self.new, [], {}), 0)
        self.assertEqual(self.calls[-1], ("ipc", "set", os.path.realpath(self.new)))
        self.assertNotIn("daemon", self.kinds())
        self.assertNotIn("awww", self.kinds())

    def test_fx_instance_down_is_a_plain_set(self):
        self.play_ok = False
        self.fx.apply(self.new, [], {})
        self.assertEqual(self.calls[-1], ("ipc", "set", os.path.realpath(self.new)))
        with open(self.fx.STATE) as f:
            self.assertEqual(f.read(), "skip")

    def video(self, framed=True):
        vid = os.path.join(self.tmp.name, "v.mp4")
        still = os.path.join(self.tmp.name, "v-frame.png")
        open(vid, "wb").close()
        open(still, "wb").close()
        self.fx.frame = lambda v: still if framed else None
        return os.path.realpath(vid), still

    def test_video_plays_on_its_first_frame(self):
        vid, still = self.video()
        self.assertEqual(self.fx.apply(vid, [], {}), 0)
        self.assertEqual(self.kinds(), ["ipc", "play"])         # nothing changes until the layer covers it
        args = self.calls[1][1]
        self.assertEqual(args[0], still)
        self.assertEqual(json.loads(args[8]), {"_target": "caelestia", "_video": vid})

    def test_video_swap_frame_then_video_on(self):
        # what the fx instance runs under its cover: `caelestia-set --extra EXTRA FRAME`
        vid, still = self.video()
        self.assertTrue(self.fx.caelestia_set(still, {"_target": "caelestia", "_video": vid}))
        self.assertEqual(self.kinds(), ["covers", "ipc", "daemon"])
        self.assertEqual(self.calls[1][:3], ("ipc", "videoOn", still))
        self.assertEqual(json.loads(self.calls[1][3]), {"type": "video", "path": vid})   # what to bring back on start
        self.assertEqual(self.calls[2][1:3], (vid, []))         # skwd-daemon plays the video itself, every screen
        self.assertEqual(self.calls[2][3], {})                  # no _target / _video leak into wall.apply

    def test_video_without_frame_is_a_plain_video_change(self):
        vid, _ = self.video(framed=False)
        self.assertEqual(self.fx.apply(vid, [], {}), 0)
        self.assertEqual(self.kinds(), ["covers", "ipc", "daemon"])
        self.assertEqual(self.calls[1][:3], ("ipc", "videoOn", ""))

    def scene(self, preview="preview.jpg"):
        d = os.path.join(self.tmp.name, "431960", "123")
        os.makedirs(d)
        if preview:
            open(os.path.join(d, preview), "wb").close()
        self.fx._we_preview = lambda we: os.path.join(d, preview) if preview and we == "123" else None
        return os.path.join(d, preview) if preview else None

    def test_scene_plays_on_its_preview(self):
        still = self.scene()
        self.assertEqual(self.fx.apply("", [], {"_we": "123"}), 0)
        self.assertEqual(self.kinds(), ["ipc", "play"])
        args = self.calls[1][1]
        self.assertEqual(args[0], still)
        self.assertEqual(json.loads(args[8]), {"_target": "caelestia", "_we": "123"})

    def test_scene_gif_preview_uses_its_first_frame(self):
        self.scene("preview.gif")
        gif_frame = os.path.join(self.tmp.name, "gif-frame.png")
        open(gif_frame, "wb").close()
        self.fx.frame = lambda v: gif_frame if v.endswith(".gif") else None
        self.fx.apply("", [], {"_we": "123"})
        self.assertEqual(self.calls[1][1][0], gif_frame)

    def test_scene_swap_preview_then_engine(self):
        still = self.scene()
        self.assertTrue(self.fx.caelestia_set(still, {"_target": "caelestia", "_we": "123"}))
        self.assertEqual(self.kinds(), ["covers", "ipc", "daemon-we"])
        self.assertEqual(self.calls[1][:3], ("ipc", "videoOn", still))
        self.assertEqual(json.loads(self.calls[1][3]), {"type": "we", "we_id": "123"})
        self.assertEqual(self.calls[2], ("daemon-we", "123", ["DP-3", "DP-1"]))   # every screen

    def test_scene_without_preview_falls_back_to_the_given_still(self):
        self.scene(preview=None)
        thumb = os.path.join(self.tmp.name, "thumb.webp")
        open(thumb, "wb").close()
        self.assertEqual(self.fx.apply(thumb, [], {"_we": "123"}), 0)
        self.assertEqual(self.calls[1][1][0], os.path.realpath(thumb))

    def test_scene_with_nothing_to_show_is_a_plain_scene_change(self):
        self.scene(preview=None)
        self.assertEqual(self.fx.apply("", [], {"_we": "123"}), 0)
        self.assertEqual(self.kinds(), ["covers", "ipc", "daemon-we"])
        self.assertEqual(self.calls[1][:3], ("ipc", "videoOn", ""))

    def test_picture_set_is_only_the_ipc(self):
        self.assertTrue(self.fx.caelestia_set(self.new, {"_target": "caelestia"}))
        self.assertEqual(self.calls, [("ipc", "set", self.new)])

    def test_skwd_target_unchanged(self):
        os.environ["WALLFX_TARGET"] = "skwd"
        self.fx.apply(self.new, [], {})
        self.assertNotIn("ipc", self.kinds())


if __name__ == "__main__":
    unittest.main()

"""wallfx's Caelestia target: the outline plays over Caelestia, which is switched by its own IPC;
awww and skwd-daemon are never touched. Everything outside wallfx is stubbed."""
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
        fx.daemon_apply = lambda *a, **k: self.calls.append(("daemon",)) or True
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

    def test_video_is_a_plain_set_for_now(self):
        vid = os.path.join(self.tmp.name, "v.mp4")
        open(vid, "wb").close()
        self.fx.apply(vid, [], {})
        self.assertEqual(self.kinds(), ["ipc"])
        self.assertEqual(self.calls[0][1], "set")

    def test_skwd_target_unchanged(self):
        os.environ["WALLFX_TARGET"] = "skwd"
        self.fx.apply(self.new, [], {})
        self.assertNotIn("ipc", self.kinds())


if __name__ == "__main__":
    unittest.main()

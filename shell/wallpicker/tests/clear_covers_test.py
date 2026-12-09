"""clear-covers only touches players of its own session (same XDG_RUNTIME_DIR), so a nested
test session can never stop the real desktop's wallpaper."""
import importlib.machinery
import importlib.util
import os
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))


def load():
    path = os.path.join(HERE, "..", "scripts", "clear-covers")
    loader = importlib.machinery.SourceFileLoader("clear_covers", path)
    mod = importlib.util.module_from_spec(importlib.util.spec_from_loader("clear_covers", loader))
    loader.exec_module(mod)
    return mod


class SameSession(unittest.TestCase):
    def setUp(self):
        self.cc = load()
        self.saved = os.environ.get("XDG_RUNTIME_DIR")

    def tearDown(self):
        if self.saved is None:
            os.environ.pop("XDG_RUNTIME_DIR", None)
        else:
            os.environ["XDG_RUNTIME_DIR"] = self.saved

    def test_own_runtime_dir_matches(self):
        # this test process started with the environment it reads from /proc
        if self.saved:
            self.assertTrue(self.cc.same_session(os.getpid()))

    def test_other_runtime_dir_is_left_alone(self):
        os.environ["XDG_RUNTIME_DIR"] = "/nonexistent/other-session"
        self.assertFalse(self.cc.same_session(os.getpid()))
        self.assertNotIn(os.getpid(), [pid for pid, _ in self.cc.procs()])

    def test_gone_process_is_left_alone(self):
        os.environ["XDG_RUNTIME_DIR"] = "/x"
        self.assertFalse(self.cc.same_session(999999999))


if __name__ == "__main__":
    unittest.main()

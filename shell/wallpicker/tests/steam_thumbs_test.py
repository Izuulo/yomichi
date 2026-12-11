"""steam-thumbs: cached thumbnails answer at once, new ones become small first-frame JPEGs,
old ones are pruned. No network: downloads go through file:// URLs."""
import importlib.machinery
import importlib.util
import io
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))


def load():
    path = os.path.join(HERE, "..", "scripts", "steam-thumbs")
    loader = importlib.machinery.SourceFileLoader("steam_thumbs", path)
    mod = importlib.util.module_from_spec(importlib.util.spec_from_loader("steam_thumbs", loader))
    loader.exec_module(mod)
    return mod


class SteamThumbs(unittest.TestCase):
    def setUp(self):
        self.st = load()
        self.dir = tempfile.mkdtemp()
        self.cache = os.path.join(self.dir, "cache")
        os.makedirs(self.cache)

    def tearDown(self):
        shutil.rmtree(self.dir)

    def run_main(self, lines):
        out = io.StringIO()
        with mock.patch.object(sys, "stdin", io.StringIO("".join(l + "\n" for l in lines))), \
                mock.patch.object(sys, "stdout", out):
            self.assertEqual(self.st.main(["steam-thumbs", self.cache]), 0)
        return [l.split("\t") for l in out.getvalue().splitlines()]

    def test_path_is_stable_per_url(self):
        a = self.st.thumb_path(self.cache, "https://x/1")
        self.assertEqual(a, self.st.thumb_path(self.cache, "https://x/1"))
        self.assertNotEqual(a, self.st.thumb_path(self.cache, "https://x/2"))
        self.assertTrue(a.endswith(".jpg"))

    def test_cached_answered_without_download_and_deduped(self):
        url = "https://example.invalid/a"
        path = self.st.thumb_path(self.cache, url)
        open(path, "wb").close()
        with mock.patch.object(self.st, "download", side_effect=AssertionError("no network")):
            got = self.run_main([url, url, "", "not a url"])
        self.assertEqual(got, [[url, path]])

    def test_failed_download_reports_empty_path(self):
        url = "https://example.invalid/b"
        with mock.patch.object(self.st, "download", side_effect=OSError("offline")):
            got = self.run_main([url])
        self.assertEqual(got, [[url, ""]])
        self.assertEqual([n for n in os.listdir(self.cache)], [], "no leftovers")

    @unittest.skipUnless(shutil.which("ffmpeg"), "ffmpeg missing")
    def test_animated_gif_becomes_small_jpeg(self):
        gif = os.path.join(self.dir, "big.gif")
        subprocess.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "testsrc=size=1280x720:rate=10",
                        "-t", "1", gif], check=True)
        path = self.st.make(self.cache, "file://" + gif)
        self.assertEqual(path, self.st.thumb_path(self.cache, "file://" + gif))
        with open(path, "rb") as f:
            self.assertEqual(f.read(2), b"\xff\xd8", "JPEG")
        w = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=width,nb_frames",
                            "-of", "csv=p=0", path], capture_output=True, text=True).stdout.strip()
        self.assertTrue(w.startswith("480"), w)
        self.assertEqual(sorted(os.listdir(self.cache)), [os.path.basename(path)], "no temp files left")

    def test_prune_removes_only_old_files(self):
        old = os.path.join(self.cache, "old.jpg")
        new = os.path.join(self.cache, "new.jpg")
        for p in (old, new):
            open(p, "wb").close()
        past = time.time() - 40 * 86400
        os.utime(old, (past, past))
        self.st.prune(self.cache)
        self.assertEqual(sorted(os.listdir(self.cache)), ["new.jpg"])


if __name__ == "__main__":
    unittest.main()

"""Offline test cases. Uses only synthetic bytes and never invokes the engine."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import warnings
import zipfile

if __package__:
    from .verify_preview5 import inspect
    from .preview5_local import ALL_VIDEOS, LOCK, stage_videos
else:
    from verify_preview5 import inspect
    from preview5_local import ALL_VIDEOS, LOCK, stage_videos


def spec(data):
    return {"size": len(data), "sha": hashlib.sha1(("blob %d\0" % len(data)).encode() + data).hexdigest()}


class LocalPackTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.archive = self.root / "example.zip"
        self.key = "gameplay/songs/test/test-chart.json"
        self.files = {self.key: spec(b"012"), "ui/test.png": spec(b"345")}

    def write(self, *pairs):
        with zipfile.ZipFile(self.archive, "w", zipfile.ZIP_DEFLATED) as out:
            for name, data in pairs:
                out.writestr(name, data)

    def test_nested_and_no_extraction(self):
        self.write(("pkg/assets/" + self.key, b"012"), ("pkg/assets/ui/test.png", b"345"),
                   ("../escape", b"ignore"), ("pkg/run.exe", b"ignore"))
        self.assertEqual(inspect(self.archive, self.files), dict.fromkeys(self.files, "ok"))
        self.assertEqual(list(self.root.iterdir()), [self.archive])

    def test_no_mixing(self):
        self.write((self.key, b"012"), ("b/ui/test.png", b"345"))
        with self.assertRaises(ValueError):
            inspect(self.archive, self.files)
        self.assertEqual(inspect(self.archive, self.files, ".")["ui/test.png"], "missing")
        self.assertEqual(inspect(self.archive, self.files, "b")[self.key], "missing")
        with self.assertRaises(ValueError):
            inspect(self.archive, self.files, "other")

    def test_duplicate(self):
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            self.write((self.key, b"012"), (self.key, b"345"))
        with self.assertRaises(ValueError):
            inspect(self.archive, self.files)

    def test_different_crc_and_size(self):
        self.write((self.key, b"210"), ("ui/test.png", b"4567"))
        self.assertEqual(inspect(self.archive, self.files), dict.fromkeys(self.files, "mismatch"))

    def test_directory(self):
        local = self.root / self.key
        local.parent.mkdir(parents=True)
        local.write_bytes(b"012")
        self.assertEqual(inspect(self.root, self.files), {self.key: "ok", "ui/test.png": "missing"})

    def test_video_inventory(self):
        manifest = json.loads(LOCK.read_text(encoding="utf-8"))
        expected = {item["path"] for item in manifest["files"]
                    if item["path"].startswith("gameplay/songs/") and item["path"].endswith((".mp4", ".mkv"))}
        self.assertEqual(expected, set(ALL_VIDEOS))
        self.assertEqual(len(expected), len(set(ALL_VIDEOS.values())))

    def test_staged_copy_is_idempotent_and_preserves_user_files(self):
        source = self.root / self.key
        source.parent.mkdir(parents=True)
        source.write_bytes(b"012")
        target = self.root / "dest"
        mapping = {self.key: "test.mkv"}
        self.assertEqual(stage_videos(self.root, target, self.files, mapping), 1)
        self.assertEqual(stage_videos(self.root, target, self.files, mapping), 0)
        (target / "test.mkv").write_bytes(b"mine")
        with self.assertRaises(ValueError):
            stage_videos(self.root, target, self.files, mapping)
        self.assertEqual((target / "test.mkv").read_bytes(), b"mine")

    def test_no_partial_copy_on_missing_source(self):
        source = self.root / self.key
        source.parent.mkdir(parents=True)
        source.write_bytes(b"012")
        target = self.root / "dest"
        mapping = {self.key: "first.mkv", "ui/test.png": "second.mkv"}
        with self.assertRaises(ValueError):
            stage_videos(self.root, target, self.files, mapping)
        self.assertFalse(target.exists())

    def test_unknown_layout(self):
        self.write(("other.json", b"ignored"), ("../" + self.key, b"012"))
        with self.assertRaises(ValueError):
            inspect(self.archive, self.files)


if __name__ == "__main__":
    unittest.main()

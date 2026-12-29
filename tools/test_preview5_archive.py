"""Offline test cases. Uses only synthetic bytes and never invokes the engine."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import warnings
import zipfile

if __package__:
    from .verify_preview5 import inspect, install, spaghetti_files
    from .preview5_local import ALL_VIDEOS, LOCK, stage_videos
else:
    from verify_preview5 import inspect, install, spaghetti_files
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

    def test_spaghetti_selection_and_integrity(self):
        pinned = {e["path"]: e for e in json.loads(LOCK.read_bytes())["files"]}
        selection = spaghetti_files(pinned)
        self.assertEqual(len(selection), 108)
        for path in ("gameplay/stages/sserafim/sserafim.json", "ui/story-mode/levels/sserafim.png",
                     "ui/freeplay/albums/spaghetti.png", "gameplay/characters/sserafim-gf/sserafim-gf.json"):
            self.assertIn(path, selection)
        self.assertFalse(any(p.startswith("gameplay/songs/tutorial/") for p in selection))
        entries = {path: spec(path.encode()) for path in selection}
        audio = "gameplay/songs/spaghetti/Inst.ogg"
        with self.assertRaises(ValueError):
            spaghetti_files({p: v for p, v in pinned.items() if p != audio})
        self.write(*[("data/" + p, p.encode()) for p in entries if p != audio])
        self.assertEqual(inspect(self.archive, entries)[audio], "missing")
        dest = self.root / "subset"
        with self.assertRaises((ValueError, KeyError)):
            install(self.archive, dest, entries)
        self.assertFalse(dest.exists())
        self.write(*[("data/" + p, p.encode()) for p in entries], ("data/secret.bin", b"skip"))
        self.assertEqual(install(self.archive, dest, entries), len(entries))
        self.assertEqual(inspect(dest, entries), dict.fromkeys(entries, "ok"))
        self.assertFalse((dest / "secret.bin").exists())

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

    def test_install_nested_zip_only_includes_manifest_files(self):
        target = self.root / "mods/Preview5"
        self.write(("pkg/" + self.key, b"012"), ("pkg/ui/test.png", b"345"),
                   ("pkg/scripts/extra.hxc", b"ignored"), ("../outside", b"ignored"))
        self.assertEqual(install(self.archive, target, self.files), 2)
        self.assertEqual(inspect(target, self.files), dict.fromkeys(self.files, "ok"))
        self.assertFalse((target / "scripts").exists())
        self.assertFalse((self.root / "outside").exists())
        with self.assertRaises(ValueError):
            install(self.archive, target, self.files)
        self.assertEqual((target / self.key).read_bytes(), b"012")

    def test_install_rejects_bad_last_entry_without_partial_output(self):
        self.write((self.key, b"012"), ("ui/test.png", b"346"))
        target = self.root / "mods/Preview5"
        with self.assertRaises(ValueError):
            install(self.archive, target, self.files)
        self.assertEqual(list(target.parent.iterdir()), [])

    def test_install_rejects_mixed_roots_and_unsafe_manifest(self):
        target = self.root / "mods/Preview5"
        self.write(("a/" + self.key, b"012"), ("b/ui/test.png", b"345"))
        for files in (self.files, {"../x": spec(b"")}, {"gameplay/../x": spec(b"")},
                      {"ui/F": spec(b""), "ui/f": spec(b"")}, {"scripts/x": spec(b"")}):
            with self.subTest(files=files), self.assertRaises(ValueError):
                install(self.archive, target, files)
        self.assertFalse(target.exists())

    def test_install_from_local_folder_keeps_source(self):
        origin = self.root / "assets"
        target = self.root / "mods/Preview5"
        for path, data in ((self.key, b"012"), ("ui/test.png", b"345")):
            (origin / path).parent.mkdir(parents=True, exist_ok=True)
            (origin / path).write_bytes(data)
        with self.assertRaises(ValueError):
            install(origin, origin / "nested", self.files)
        self.assertEqual(install(origin, target, self.files), 2)
        self.assertEqual(inspect(origin, self.files), inspect(target, self.files))
        self.assertEqual((origin / self.key).read_bytes(), b"012")

    def test_install_forbids_symlink_entries(self):
        entry = zipfile.ZipInfo("ui/test.png")
        entry.create_system = 3
        entry.external_attr = 0o120777 << 16
        self.write((self.key, b"012"), (entry, b"345"))
        with self.assertRaises(ValueError):
            install(self.archive, self.root / "pack", self.files)
        self.assertFalse((self.root / "pack").exists())

    def test_fully_synthetic_pack_uses_all_manifest_paths(self):
        # Exercise the entire directory layout with tiny, non-game test data.
        paths = [item["path"] for item in json.loads(LOCK.read_bytes())["files"]]
        contents = {p: str(i).encode("ascii") for i, p in enumerate(paths)}
        files = {path: spec(data) for path, data in contents.items()}
        self.write(*(("nested/" + path, data) for path, data in contents.items()))
        target = self.root / "mods/Preview5"
        self.assertEqual(install(self.archive, target, files, "nested"), len(paths))
        self.assertEqual(inspect(target, files), dict.fromkeys(paths, "ok"))

    def test_unknown_layout(self):
        self.write(("other.json", b"ignored"), ("../" + self.key, b"012"))
        with self.assertRaises(ValueError):
            inspect(self.archive, self.files)


if __name__ == "__main__":
    unittest.main()

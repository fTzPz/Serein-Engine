"""Offline tests for importing a privately supplied playtest and checking its stage."""
import hashlib
from pathlib import Path
import tempfile
import unittest
import zipfile

if __package__:
    from .import_preview5_playtest import prepare, release_files
    from .audit_preview5_playtest import BASE, audio_inputs, inspect
else:
    from import_preview5_playtest import prepare, release_files
    from audit_preview5_playtest import BASE, audio_inputs, inspect


def spec(data):
    return {"size":len(data), "sha":hashlib.sha1(b"blob %d\0"%len(data)+data).hexdigest()}


class PlaytestTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.src, self.dest = self.root/"pack.zip", self.root/"ready"
        self.entries = {"gameplay/test.json":spec(b"{}\n"), "ui/x.png":spec(b"a\r\nb")}

    def archive(self, data=b"a\r\nb"):
        with zipfile.ZipFile(self.src, "w") as archive:
            archive.writestr("build/assets/gameplay/test.json", b"{}\r\n")
            archive.writestr("build/assets/ui/x.png", data)
            archive.writestr("build/assets/../skip", b"not a resource")
            archive.writestr("build/game.exe", b"not a resource")

    def test_import_only_inventory_and_normalize_known_text(self):
        self.archive()
        self.assertEqual(prepare(self.src, self.dest, self.entries),1)
        self.assertEqual((self.dest/"gameplay/test.json").read_bytes(),b"{}\n")
        self.assertEqual((self.dest/"ui/x.png").read_bytes(),b"a\r\nb")
        self.assertEqual({p.name for p in self.dest.rglob("*") if p.is_file()}, {"x.png","test.json","pack.json"})
        with self.assertRaises(ValueError):
            prepare(self.src, self.dest, self.entries)

    def test_reject_modified_media_without_partial_install(self):
        self.archive(b"x\r\nb")
        with self.assertRaisesRegex(ValueError,"Digest mismatch"):
            prepare(self.src, self.dest, self.entries)
        self.assertFalse(self.dest.exists())

    def test_reject_ambiguous_pack(self):
        self.archive()
        with zipfile.ZipFile(self.src,"a") as archive:
            archive.writestr("other/gameplay/test.json",b"{}\n")
        with self.assertRaises(ValueError):
            prepare(self.src,self.dest,self.entries)
        self.assertFalse(self.dest.exists())

    def test_validator_failure_rolls_back(self):
        self.archive()
        def invalid(*_):
            raise ValueError("Invalid metadata")
        with self.assertRaisesRegex(ValueError,"Invalid metadata"):
            prepare(self.src,self.dest,self.entries,validate=invalid)
        self.assertFalse(self.dest.exists())

    def test_named_variation_and_explicit_take(self):
        meta = {"playData":{"characters":{"player":"bf","opponent":"dad","instrumental":"erect"}},
                "offsets":{"vocals":{"dad":-8}}}
        def delay():
            tracks = audio_inputs(release_files(),"dadbattle","-erect",meta)
            return tracks["gameplay/songs/dadbattle/Voices-dad-erect.ogg"][1]
        self.assertEqual(delay(),-8)
        meta["offsets"]["altVocals"]={"erect":{"dad":5}}
        self.assertEqual(delay(),5)

    @unittest.skipUnless((BASE/"example_mods/Preview5/pack.json").is_file(), "Local playtest not installed")
    def test_installed_playtest(self):
        result = inspect(BASE/"example_mods/Preview5")
        self.assertEqual([result[k] for k in ("assets","variants","charts","selectedVoices")],[2176,61,166,119])
        self.assertEqual(sum(result["diner"]["events"].values()),468)
        self.assertEqual(sum(result["diner"]["clips"].values()),91)
        self.assertEqual(len(result["diner"]["custom"]),11)
        for data in result["diner"]["mouthTimelines"].values():
            self.assertEqual(data,{"frames":4103,"keys":1273})


if __name__ == "__main__":
    unittest.main()

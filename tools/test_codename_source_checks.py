"""Non-executing script inventory and source contracts, without a Haxe build."""
from pathlib import Path
import re
from tempfile import TemporaryDirectory
import unittest

if __package__:
    from .audit_codename_scripts import CNE, ROOT, EXTS, SEP, audit
else:
    from audit_codename_scripts import CNE, ROOT, EXTS, SEP, audit


class Inventory(unittest.TestCase):
    def inspect(self, files):
        with TemporaryDirectory() as work:
            for name, source in files.items():
                dest = Path(work) / name
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_text(source)
            return audit(Path(work))

    def test_mask(self):
        data = self.inspect({"mod.hx": """// function onLost() {}
          /* executeEvent({name:"x"}); */ var s='function onGhost() {}';
          var rx=~/function onVoid()/; function onCameraMove(e) { }
          class Nested {function onCameraMove() {}}
        """})
        self.assertEqual({"onCameraMove": 1}, data["callbacks"])
        self.assertFalse(data["executeEvent"])
        self.assertFalse(data["warnings"])

    def test_pack(self):
        result = self.inspect({"script.pack": "\ufeffa.HXC"+SEP+"function create() {}"+SEP+'function onFake() {}',
                               "legacy.pack": "function onFocusLost() {}", "other.pack": "file.lua"+SEP+"print()",
                               "ignore.lua": "function create() end", "other.sscript": ""})
        self.assertEqual(result["scriptCount"], 2)
        self.assertEqual(result["callbacks"], {"create": 1, "onFocusLost": 1})
        self.assertEqual(len(result["warnings"]), 1)

    def test_loader_agreement(self):
        loader = (CNE / "CodenameModAssets.hx").read_text()
        declaration = loader.split("extensions =", 1)[1].split(";", 1)[0]
        self.assertEqual({"." + e for e in re.findall("'([a-z]+)'", declaration)}, EXTS)
        self.assertIn(SEP, (CNE / "CodenameScriptSource.hx").read_text())

    def test_events(self):
        result = self.inspect({"mod.hx": """
            function executeEvent(e) {}
            executeEvent({ params: [{name:"Not It"}], name:"Camera Zoom" });
            executeEvent({ "name": 'Camera Position', params: [] });
            executeEvent({name:"Test Only"});
            executeEvent({name:"Custom"+mode});
            executeEvent(variable);
        """})
        self.assertEqual(result["executeEvent"], {"Camera Zoom": 1, "Camera Position": 1,
                                                 "Test Only": 1, "<dynamic>": 2})
        self.assertEqual(result["noBuiltinCase"], ["<dynamic>", "Test Only"])

    def test_custom_hooks(self):
        result = self.inspect({"mod.hx": """
          function postCustom() {} function onSubstateOpen(e) {} function onSubstateOpen() {}
          function onNotKnownHere() {} scripts.call("postCustom");
        """})
        self.assertEqual(result["unrecognizedCallbacks"], ["onNotKnownHere"])
        self.assertEqual(len(result["warnings"]), 1)
        self.assertIn("onSubstateOpen", result["warnings"][0])

    def test_shaders(self):
        result = self.inspect({"mod.hx": """
            new CustomShader('shaders/glow.frag'); new CustomShader("coloredVignette");
            new CustomShader("bad"); new CustomShader("../no");
        """, "shaders/glow.gles.frag": "#define mainImage main\nvoid mainImage(){}",
              "shaders/missing.vert": "//void main(){}"})
        self.assertEqual(result["bundledShaders"], ["coloredVignette"])
        self.assertEqual(result["unresolvedShaders"], ["../no", "bad"])
        self.assertEqual(len(result["warnings"]), 1)
        self.assertIn("missing.vert", result["warnings"][0])

    def test_mod_fixture(self):
        report = audit(ROOT / "codename_mods/Compatibility-Test")
        self.assertGreaterEqual(report["scriptCount"], 5)
        for key in ("noBuiltinCase", "unrecognizedCallbacks", "warnings", "unresolvedShaders"):
            self.assertEqual(report[key], [], key)

    def test_pause_order(self):
        game = (ROOT / "source/states/PlayState.hx").read_text()
        pause = game.split("function openPauseMenu()", 1)[1].split("openSubState(nextPause)", 1)[0]
        guard = pause.index("allowSubstate(this,nextPause,true)")
        for op in ("emitSongEvent('PAUSE')", "persistentUpdate = false", "FlxG.sound.music.pause()"):
            self.assertLess(guard, pause.index(op))
        self.assertIn("acceptedPause == SubState", game)
        self.assertIn("CodenameCompat.executeEvent(this,event)", game)

    def test_texture_transaction(self):
        stage = (ROOT / "source/states/editors/StageEditorState.hx").read_text()
        replacement = stage.split("function set_image(v:String)", 1)[1]
        self.assertLess(replacement.index("bindSheetClips(probe)"), replacement.index("sprite.frames = sheet"))
        self.assertIn("bindSheetClips(sprite)", replacement)
        editor = (ROOT / "source/states/editors/CharacterEditorState.hx").read_text()
        self.assertIn("character.imageFile = previous", editor)
        self.assertIn("Missing animation ", editor)
        self.assertIn("key + '.json', TEXT", editor)


if __name__ == "__main__":
    unittest.main()

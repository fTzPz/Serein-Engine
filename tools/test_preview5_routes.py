"""Offline negative cases for the catalog and static menu contracts. No media required."""
from collections import Counter
import json
import unittest

if __package__:
    from .audit_preview5_routes import LOCK, ROOT, audit, read_weeks, reference
    from .audit_serein_content import active_haxe_source
else:
    from audit_preview5_routes import LOCK, ROOT, audit, read_weeks, reference
    from audit_serein_content import active_haxe_source


def source(path):
    return (ROOT / "source" / path).read_text(encoding="utf-8")


class CampaignRoutes(unittest.TestCase):
    def setUp(self):
        self.entries = {item["path"]: item for item in json.loads(LOCK.read_bytes())["files"]}
        self.weeks = read_weeks()
        self.files = set()
        for (song, diff), (_, folder) in reference(self.entries).items():
            if song == "spaghetti":
                continue
            suffix = "" if diff == "normal" else "-" + diff
            self.files.add(f"assets/shared/data/{folder}/{folder}{suffix}.json")
            self.files.add(f"assets/songs/{folder}/Inst.ogg")

    def test_route_counts_and_normal_alias(self):
        self.files.remove("assets/shared/data/tutorial/tutorial.json")
        self.files.add("assets/shared/data/tutorial/tutorial-normal.json")
        found, pending = audit(self.files, self.weeks, self.entries)
        self.assertEqual(Counter(found.values()), {"base": 78, "erect": 34, "pico": 45, "bf": 6})
        self.assertEqual(len(pending), 3)

    def test_missing_charts_must_not_fall_back_to_the_original(self):
        for path in ("senpai-erect/senpai-erect-nightmare", "roses-(pico-mix)/roses-(pico-mix)-easy",
                     "lit-up-(bf-mix)/lit-up-(bf-mix)-hard", "thorns/thorns"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                audit(self.files - {"assets/shared/data/" + path + ".json"}, self.weeks, self.entries)

    def test_misdirected_erect_and_missing_inst(self):
        with self.assertRaises(ValueError):
            audit(self.files | {"assets/shared/data/senpai/senpai-erect.json"}, self.weeks, self.entries)
        with self.assertRaises(ValueError):
            audit(self.files - {"assets/songs/darnell-(bf-mix)/Inst.ogg"}, self.weeks, self.entries)

    def test_story_order_and_hidden_mixes(self):
        self.weeks["week6"]["songs"].reverse()
        with self.assertRaises(ValueError):
            audit(self.files, self.weeks, self.entries)
        self.weeks["week6"]["songs"].reverse()
        self.weeks["week6-pico"]["hideFreeplay"] = True
        with self.assertRaises(ValueError):
            audit(self.files, self.weeks, self.entries)

    def test_menu_and_loader_contracts(self):
        for target in ({"windows", "desktop"}, {"android", "mobile"}):
            for profile in (set(), {"lime_bgfx", "lime_miniaudio", "SEREIN_PREVIEW5"}):
                flags = target | profile | {"cpp", "sys", "MODS_ALLOWED", "target.threaded"}
                menu = active_haxe_source(source("states/FreeplayState.hx"), flags)
                psych = active_haxe_source(source("states/FreeplayState_Psych.hx"), flags)
                loader = active_haxe_source(source("states/LoadingState.hx"), flags)
                for view in (menu, psych):
                    for token in ("NativeSong.catalog()", "NativeSong.load(", "Difficulty.loadFromWeek(",
                                  "Song.loadFromJson(", "curDifficulty = -1"):
                        self.assertIn(token, view, token)
                self.assertEqual("previewStreams.load(" in menu, bool(profile))
                self.assertIn("autoFreeplayPreview", menu)
                self.assertIn("PSliceSongPaths.resolve(songKey, chart,", menu)
                self.assertIn("loadSongMeta(song, previewFolder(song))", menu)
                self.assertIn("Song.resourceFolder(song)", loader)
                self.assertIn("StageData.interfaceStyle(stageData)", loader)
                self.assertNotIn("PlayState.isPixelStage", loader)
                self.assertIn("Paths.cacheBitmap(key, null, bitmap)", loader)
                self.assertLess(loader.index("requestedBitmaps = [];"), loader.index("Paths.cacheBitmap("))

    def test_editor_assets(self):
        stage = source("states/editors/StageEditorState.hx")
        validator = source("backend/StageImageImport.hx")
        self.assertIn("StageImageImport.installedAtlas(png,key)", stage)
        self.assertIn("Paths.getAtlas(v, null, false)", stage)
        self.assertLess(validator.index("BitmapData.fromBytes"), validator.index("File.saveBytes"))
        self.assertEqual(validator.count("checkAtlas(png, ext,"), 2)
        chart = source("states/editors/ChartingState.hx")
        self.assertIn("clearSelection(previousSelection)", chart)
        self.assertIn("clearSelection(audioSelection)", chart)
        self.assertIn("selection.vocalPaths()", chart)

    def test_script_profiles(self):
        for adapter in ("FunkinLua", "HScript", "SScriptAdapter", "SScript24Adapter", "HScript270Adapter"):
            self.assertIn("ClientPrefs.data.isolateScriptErrors", source("psychlua/" + adapter + ".hx"))
        self.assertIn("default: 'Off'", source("backend/ScriptRuntimeProfile.hx"))
        self.assertIn("diagnostics.report('hxc-song'", source("backend/NativeSong.hx"))
        for flags in ({"windows"}, {"android"}):
            self.assertIn("function sortAlphabetically", active_haxe_source(source("backend/CoolUtil.hx"), flags))


if __name__ == "__main__":
    unittest.main()

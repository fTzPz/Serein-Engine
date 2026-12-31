"""Offline fixtures and static contracts. Never install libraries or launch Haxe."""
import json
from pathlib import Path
import re
import tempfile
import unittest
import xml.etree.ElementTree as ET

if __package__:
    from .audit_character_atlases import missing_indices, check_animate, animate_index, frames
    from .audit_serein_content import active_haxe_source, stage_implementations
    from .preview5_campaigns import bindings, voice_path
    from .setup_deps import choose_profile, reserve_profile
else:
    from audit_character_atlases import missing_indices, check_animate, animate_index, frames
    from audit_serein_content import active_haxe_source, stage_implementations
    from preview5_campaigns import bindings, voice_path
    from setup_deps import choose_profile, reserve_profile

ROOT = Path(__file__).resolve().parents[1]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8-sig")


BASE = json.loads(read("tools/dependency-lock.json"))
PREVIEW = json.loads(read("tools/preview5-backends.lock.json"))
LOCK = json.loads(read("tools/preview5-assets.lock.json"))
NATIVE = {"lime_bgfx", "lime_miniaudio", "lime_funkin", "SEREIN_PREVIEW5"}


class BackendProfiles(unittest.TestCase):
    def test_pins(self):
        merged = choose_profile("preview5", BASE, PREVIEW)
        self.assertEqual(LOCK["sourceCommit"], PREVIEW["sourceCommit"])
        self.assertEqual(set(merged), set(BASE))
        self.assertEqual(choose_profile("standard", BASE, PREVIEW), BASE)
        self.assertEqual(merged["flixel"], BASE["flixel"])
        self.assertNotIn("native_url", merged["lime"])
        links = merged["lime"]["submodules"]
        for lib in ("bgfx", "bimg", "bx", "miniaudio"):
            self.assertRegex(links["project/lib/" + lib], r"^[0-9a-f]{40}$")
        patch = merged["openfl"]["patches"][0]
        self.assertNotEqual(patch["before_sha256"], patch["after_sha256"])
        for field in ("before_sha256", "after_sha256"):
            self.assertRegex(patch[field], r"^[0-9a-f]{64}$")
        source = read(patch["path"])
        self.assertIn("__buffer.data.byteLength", source)
        self.assertIn("audioSource.currentTime = startTime", source)

    def test_profile_collision(self):
        with tempfile.TemporaryDirectory() as t:
            path = Path(t)
            reserve_profile(path, "preview5")
            reserve_profile(path, "preview5")
            with self.assertRaises(ValueError):
                reserve_profile(path, "standard")
        with tempfile.TemporaryDirectory() as t:
            path = Path(t)
            (path / "lime").mkdir()
            with self.assertRaises(ValueError):
                reserve_profile(path, "preview5")
            reserve_profile(path, "standard")

    def test_incomplete_profile(self):
        with self.assertRaises(ValueError):
            choose_profile("preview5", BASE, {"overrides": {"lime": BASE["lime"]}})
        with self.assertRaises(ValueError):
            choose_profile("unknown", BASE, PREVIEW)

    def test_audio_manager(self):
        project = ET.parse(ROOT / "Project.xml")
        self.assertEqual("SEREIN_PREVIEW5", project.find(".//classpath[@name='backends/openal']").get("unless"))
        self.assertFalse((ROOT / "source/lime/media/AudioManager.hx").exists())
        self.assertTrue((ROOT / "backends/openal/lime/media/AudioManager.hx").is_file())
        for flags in (set(), NATIVE):
            self.assertNotIn("#error", active_haxe_source(read("source/Main.hx"), flags))
        for flags in ({"lime_miniaudio"}, {"SEREIN_PREVIEW5"}, NATIVE | {"lime_openal"}):
            self.assertIn("#error", active_haxe_source(read("source/Main.hx"), flags))

    def test_renderer_separation(self):
        for target in ({"windows", "desktop"}, {"android", "mobile"}):
            flags = target | {"cpp", "sys", "HSCRIPT_ALLOWED"}
            for file in ("shaders/ErrorHandledShader", "shaders/flixel/system/FlxShader",
                         "backend/codename/CodenameShader", "backend/SereinReviewSmoke",
                         "backend/AssetCache", "backend/Native"):
                code = read("source/" + file + ".hx")
                active = active_haxe_source(code, flags | NATIVE)
                self.assertNotRegex(active, r"__createGLProgram|\.glProgram\b|context3D\.gl\b|bitmap\.disposeImage\(\)")
            shader = read("source/shaders/ErrorHandledShader.hx")
            self.assertIn("__createGLProgram", active_haxe_source(shader, flags))
            self.assertEqual(active_haxe_source(shader, flags | NATIVE).count("super.__initGL();"), 4)

    def test_session_scope(self):
        code = read("source/backend/audio/SongStreams.hx")
        self.assertNotIn("AudioBuffer.fromFile", active_haxe_source(code, {"sys"}))
        mini = active_haxe_source(code, {"sys"} | NATIVE)
        self.assertIn("AudioBuffer.fromFile(path, true)", mini)
        self.assertNotIn("currentTrackedSounds", mini)
        self.assertIn("owned.resize(0)", mini)
        for state in ("PlayState", "FreeplayState", "FreeplayState_Psych"):
            src = read("source/states/" + state + ".hx")
            self.assertIn("songStreams.load(", src)
            self.assertIn("songStreams.dispose()", src)
        editor = read("source/states/editors/ChartingState.hx")
        self.assertNotIn("songStreams.load(", editor)
        self.assertIn("SongPcm.peaks", editor)
        self.assertIn(".delayMs", editor)

    def test_pcm_bounds(self):
        pcm = read("source/backend/audio/SongPcm.hx")
        self.assertIn("raw.sub(view.byteOffset, view.byteLength)", pcm)
        self.assertIn("Std.int(pcm.length / stride)", pcm)
        self.assertIn("for (frame in begin...limit)", pcm)
        self.assertIn("value -= 65536", pcm)
        self.assertNotIn("buffer.data.length", read("source/backend/SongGeneratorJob.hx"))


class AuthoredBindings(unittest.TestCase):
    def test_multi_case_stage_routes(self):
        result = stage_implementations(read("source/states/PlayState.hx"))
        for stage in ("school", "schoolErect", "schoolPico"):
            self.assertEqual(result[stage], "School")
            self.assertEqual(json.loads(read("assets/shared/stages/" + stage + ".json"))["stageUI"], "pixel")
        self.assertEqual(result["schoolEvilErect"], "SchoolEvil")
        self.assertEqual(result["philly"], "Philly")
        self.assertEqual(result["tankmanBattlefieldErect"], "Tank")
        self.assertEqual(result["phillyBlazin"], "PhillyBlazin")

    def test_stem_specificity_and_silence(self):
        entries = {"Voices-bf-pixel.ogg", "Voices-bf-erect.ogg"}
        self.assertEqual(voice_path(entries, "", "bf-pixel", "-erect"), "Voices-bf-erect.ogg")
        self.assertEqual(voice_path(entries, "", "bf-pixel", ""), "Voices-bf-pixel.ogg")
        self.assertIsNone(voice_path(entries, "", "missing", ""))
        with self.assertRaises(ValueError):
            voice_path(entries, "", "../bf", "")
        info = {"characters": {"player": "a", "opponent": "b", "opponentVocals": []}}
        files = {"gameplay/songs/test/Inst.ogg", "gameplay/songs/test/Voices-b.ogg",
                 "gameplay/characters/a/a.json", "gameplay/characters/b/b.json"}
        self.assertEqual(bindings(files, "test", "", info), set())
        info["characters"]["playerVocals"] = ["missing"]
        with self.assertRaises(ValueError):
            bindings(files, "test", "", info)

    def test_indexed_sheet(self):
        names = {"dance0001.png", "dance0002.png", "sad 0000"}
        self.assertEqual(missing_indices(names, "dance", [1, 2, 1, 3]), [3])
        self.assertEqual(missing_indices(names, "sad", [0]), [])
        with self.assertRaises(ValueError):
            missing_indices(names, "other", [])
        with tempfile.TemporaryDirectory() as t:
            path = Path(t) / "atlas.txt"
            path.write_text("walk 0 = 1 1 32 32\nwalk 0 = 2 2 32 32\n")
            with self.assertRaises(ValueError):
                frames(path)

    def test_animate_labels_and_symbols(self):
        index = animate_index({"AN": {"SN": "main", "TL": {"L": [{"FR": [
            {"N": "intro", "I": 0, "DU": 3}]}]}}, "SD": {"S": []}})
        check_animate(index, {"name": "intro", "atlasAnimType": "framelabel"})
        check_animate(index, {"name": "main", "indices": [2, 0, 2]})
        with self.assertRaises(ValueError):
            check_animate(index, {"name": "intro"})
        with self.assertRaises(ValueError):
            check_animate(index, {"name": "main", "indices": [3]})
        data = json.loads(read("assets/shared/characters/pico-holding-nene-dead.json"))
        self.assertTrue(all(a["atlasAnimType"] == "framelabel" for a in data["animations"]))

    def test_options_and_script_recovery(self):
        prefs = read("source/backend/ClientPrefs.hx")
        dashboard = read("source/states/SereinOptionsState.hx")
        for key in ("cameraPulseStrength", "hudPulseStrength", "isolateScriptErrors", "streamSongAudio"):
            self.assertIn("var " + key + ":", prefs)
            self.assertIn("'" + key + "'", dashboard)
        self.assertIn("if (modOwned) return;", read("source/options/Option.hx"))
        for file in ("FunkinLua", "HScript"):
            self.assertIn("ClientPrefs.data.isolateScriptErrors", read("source/psychlua/" + file + ".hx"))
        self.assertIn("Lua.gettop(lua) - stackBase", read("source/psychlua/FunkinLua.hx"))
        play = read("source/states/PlayState.hx")
        self.assertIn("setCameraBaseZoom(z);", play)
        self.assertIn("gameBeatPulse.shift(camGame.zoom,target-defaultCamZoom)", play)


class MenuRoutes(unittest.TestCase):
    def targets(self):
        for platform in ({"desktop", "windows"}, {"mobile", "android"}):
            for extra in (set(), NATIVE | {"SEREIN_3D", "MODS_ALLOWED", "TRANSLATIONS_ALLOWED",
                                            "MODCHARTS_NOTITG_ALLOWED", "LUA_ALLOWED", "HSCRIPT_ALLOWED"}):
                yield platform | extra | {"sys", "cpp"}

    def test_editor_entries(self):
        for flags in self.targets():
            text = active_haxe_source(read("source/states/editors/MasterEditorMenu.hx"), flags)
            ids = re.findall(r"\{id:'([^']+)'", text)
            self.assertGreaterEqual(len(ids), 19)
            self.assertEqual(len(ids), len(set(ids)))
            constructors = {}
            for cases, name in re.findall(r"case\s+([^:]+):[^\n]*?new\s+(\w+State)\(", text):
                for key in re.findall(r"'([^']+)'", cases):
                    constructors[key] = name
            self.assertEqual(set(ids) - {"logs"}, set(constructors))
            for key, name in constructors.items():
                self.assertTrue((ROOT / "source/states/editors" / (name + ".hx")).is_file(), key)
            self.assertEqual("3d" in ids, "SEREIN_3D" in flags)
            self.assertEqual("logs" in ids, "desktop" in flags)

    def test_options_targets(self):
        prefs = read("source/backend/ClientPrefs.hx").split("class ClientPrefs")[0]
        for flags in self.targets():
            view = active_haxe_source(read("source/states/SereinOptionsState.hx"), flags)
            legacy = active_haxe_source(read("source/options/OptionsState.hx"), flags)
            keys = re.findall(r"(?:item|slider|choices)\('[^']+',\s*'([^']+)'", view)
            self.assertGreater(len(keys), 25)
            for key in keys:
                self.assertRegex(prefs, r"\bvar\s+" + re.escape(key) + r"\s*:")
            actions = set(re.findall(r"action\('[^']+',\s*'([^']+)'", view))
            handlers = set(re.findall(r"(?:case\s+|row.target == )'([^']+)'", view + legacy))
            self.assertFalse(actions - handlers, actions - handlers)
            self.assertEqual("streamSongAudio" in keys, "lime_miniaudio" in flags)
            self.assertEqual("mobileShaderPrecision" in keys, "mobile" in flags and "lime_bgfx" not in flags)

    def test_stage_texture_import(self):
        code = read("source/backend/StageImageImport.hx")
        self.assertLess(code.index("checkAtlas(png, ext,"), code.index("function write(path:"))
        self.assertIn("left + sw > width || top + sh > height", code)
        self.assertIn("names.exists(name)", code)
        self.assertIn("count == 0", code)
        editor = read("source/states/editors/CharacterEditorState.hx")
        self.assertEqual(editor.count("commitOffset(anims[curAnim]);"), 3)
        self.assertIn("anim.offsets == null || anim.offsets.length != 2", editor)


if __name__ == "__main__":
    unittest.main()

"""Static source contracts and offline campaign tests. No compiler or device required."""
import json
from pathlib import Path
import re
import unittest

if __package__:
    from .audit_serein_content import active_haxe_source, event_commands
    from .preview5_campaigns import campaigns
    from .preview5_local import LOCK, catalog
else:
    from audit_serein_content import active_haxe_source, event_commands
    from preview5_campaigns import campaigns
    from preview5_local import LOCK, catalog

ROOT = Path(__file__).resolve().parents[1]
FILES = {f["path"]: f for f in json.loads(LOCK.read_bytes())["files"]}
TARGETS = [{"cpp", "sys", "windows"}, {"cpp", "sys", "mobile", "android"}]
NATIVE = {
    "FocusCamera", "ZoomCamera", "SetCameraBop", "BopCameraOnce", "PlayAnimation",
    "SetHealthIcon", "RenderDistance", "ScrollVelocity", "ScrollSpeed", "CustomEvent",
    "SetTargetBopSpeed", "EnableMask", "DisableMask",
}
CUES = {"sserafim" + suffix for suffix in (
    "Show", "Sing", "Dark", "Lights", "Cover", "PulseLights", "Kick",
    "Flash", "GuitarVibration", "Beautiful", "End")}


def source(path):
    return (ROOT / path).read_text(encoding="utf-8")


class Campaigns(unittest.TestCase):
    def test_inventory(self):
        rows = catalog(FILES)
        self.assertEqual(len(rows), 61)
        self.assertEqual(len({song for song, *_ in rows}), 27)
        ids = {Path(p).stem for p in FILES if re.fullmatch(r"ui/story-mode/levels/[^/]+\.json", p)}
        self.assertEqual(ids, {"tutorial", "weekend1", "sserafim"} | {"week" + str(i) for i in range(1, 8)})
        self.assertIn("gameplay/songs/spaghetti/spaghetti-metadata.json", FILES)

    def test_intersection_and_order(self):
        songs = {"a": {"": ["normal", "hard"], "-x": ["very-hard"]},
                 "b": {"": ["hard", "normal"], "-x": ["medium"]},
                 "c": {"": ["hard"]}}
        self.assertEqual(campaigns({"level": ["b", "a"]}, songs), [("level", "", ["hard", "normal"])])
        self.assertEqual(campaigns({"level": ["a", "c"]}, songs), [("level", "", ["hard"])])
        with self.assertRaises(ValueError):
            campaigns({"level": ["a", "missing"]}, songs)
        with self.assertRaises(ValueError):
            campaigns({"level": []}, songs)

    def test_story_route(self):
        for file in ("states/StoryMenuState", "states/PlayState", "substates/PauseSubState"):
            self.assertIn("NativeStory.load(", source("source/" + file + ".hx"))
        self.assertIn("mix.difficulties.indexOf(name)", source("source/backend/NativeStory.hx"))
        self.assertIn("m.variation == first.variation", source("shared/serein/play/PackCampaign.hx"))

    def test_native_commands(self):
        converter = source("shared/serein/converter/VSliceEvents.hx")
        codec = source("shared/serein/converter/ChartEventCodec.hx")
        self.assertFalse(NATIVE - set(re.findall(r"case '([^']+)'", converter)))
        commands = set(re.findall(r"add\(t,\s*'([^']+)'", converter))
        self.assertIn("V-Slice Prop Animation", commands)
        self.assertIn("V-Slice Bop Camera Once", commands)
        for target in TARGETS:
            defines = target | {"MODS_ALLOWED", "flxanimate", "VIDEOS_ALLOWED"}
            game = active_haxe_source(source("source/states/PlayState.hx"), defines)
            game += active_haxe_source(source("source/states/stages/CampaignLighting.hx"), defines)
            editor = active_haxe_source(source("source/states/editors/ChartingState.hx"), defines)
            for cmd in commands:
                with self.subTest(target=target, command=cmd):
                    for body in (game, editor, codec):
                        self.assertTrue("'" + cmd + "'" in body, cmd)

    def test_school_dialogue_assets(self):
        for name in ("School", "SchoolEvil"):
            stage = source(f"source/states/stages/{name}.hx")
            self.assertIn("SchoolDialogue.lines(dialogueFolder())", stage)
            self.assertIn("Song.resourceName(PlayState.SONG)", stage)
            self.assertIn("if (lines.length == 0) return", stage)
        reader = source("source/backend/SchoolDialogue.hx")
        for token in ("NativeSong.schoolDialogue()", "ClientPrefs.data.language", "'_safe'",
                      "Paths.txt(base)", "Paths.json(base)", "AssetLoader.exists(file, AssetType.TEXT)",
                      "PackDialogue.read(", "'-(pico-mix)'", "'-erect'"):
            self.assertIn(token, reader)

    def test_cutscene_queue_routing(self):
        editor = source("source/states/editors/CutsceneEditorState.hx")
        game = source("source/states/PlayState.hx")
        for code in (editor, game):
            self.assertIn("SereinCutsceneIntro.forMode(", code)
            self.assertIn("SereinCutsceneIntro.readQueue(", code)
        self.assertIn("SereinCutsceneIntro.writeQueue(snapshot())", editor)
        self.assertIn("SereinCutsceneIntro.MAX_CLIPS", editor)
        self.assertIn("Song.resourceName(SONG)", game)

    def test_audio_timing_paths(self):
        for name in ("FreeplayState", "FreeplayState_Psych", "PlayState", "editors/ChartingState"):
            code = source(f"source/states/{name}.hx")
            with self.subTest(state=name):
                self.assertIn("VocalTrack(", code)
                self.assertIn(".offsetForRole(", code)
        for target in TARGETS:
            play = active_haxe_source(source("source/states/PlayState.hx"), target | {"MODS_ALLOWED"})
            self.assertIn("syncSuspended = false", play)
            self.assertIn("SongAudioPlayback.correctDrift(", play)
            self.assertIn("masterTime + Conductor.offset", play)
            self.assertNotIn("Thread.create(", play[play.index("function runSongSyncThread"):])

    def test_stage_bindings(self):
        stage = source("source/states/stages/DinerStage.hx")
        decoder = source("shared/serein/play/DinerEvents.hx")
        self.assertEqual(set(re.findall(r"case '(sserafim\w+)'", stage)), CUES)
        self.assertEqual(set(re.findall(r"'(sserafim\w+)'", decoder)), CUES)
        self.assertIn("frame.isReplay", stage)
        self.assertIn("ClientPrefs.data.flashing", stage)
        for name in ("cutscene-main", "gf-get-up", "bf-get-up"):
            self.assertIn(f"gameplay/stages/sserafim/cutscene/{name}/Animation.json", FILES)
        for name in ("door-kick-1", "door-kick-2", "cutscene/end-1", "cutscene/end-2", "cutscene/start-cutscene"):
            self.assertIn(f"gameplay/stages/sserafim/sounds/{name}.ogg", FILES)

    def test_stress_mask_order(self):
        rows = json.loads(source("assets/shared/data/stress-(pico-mix)/events.json"))["events"]
        state = None
        found = 0
        for row in sorted(rows, key=lambda x: x[0]):
            for cmd in event_commands(row):
                if cmd[:2] == ["Change Character", "dad"]:
                    state = cmd[2]
                if cmd[0] == "EnableMask":
                    found += 1
                    self.assertEqual(state, "tankman-bloody")
        self.assertGreater(found, 0)
        self.assertIn("gameplay/stages/tankmanBattlefieldErect/masks/mask-tankman-bloody.png", FILES)

    def test_editors_preserve_native_layers(self):
        stage = source("source/states/editors/StageEditorState.hx")
        character = source("source/states/editors/CharacterEditorState.hx")
        for editor in (stage, character):
            self.assertIn("addEditorIds('characters'", editor)
        self.assertIn("addEditorIds('stages'", stage)
        self.assertIn("Reflect.copy(sourceData)", stage)
        self.assertIn("new Map<Int,FlxSprite>()", stage)
        self.assertNotIn("stageSprites[spr.ID] =", stage)
        self.assertNotIn("cast (target.sprite, ModchartSprite)", stage)
        self.assertIn("if (!byIndex.exists(index)) layer.markMissing()", stage)
        self.assertIn("character.authoredDanceEvery", character)

    def test_song_hook_dispatch(self):
        adapter = source("shared/serein/scripting/SongClassAdapter.hx")
        play = source("source/states/PlayState.hx")
        hooks = dict(re.findall(r"event:'([A-Z_]+)', method:'(\w+)'", adapter))
        self.assertEqual(hooks["CUSTOM_EVENT"], "onCustomEvent")
        for kind in ("COUNTDOWN_START", "SONG_RETRY", "CUTSCENE_START", "CUTSCENE_PAUSE",
                     "CUTSCENE_RESUME", "CUTSCENE_END", "CUSTOM_EVENT"):
            self.assertIn(kind, hooks)
            self.assertIn("'" + kind + "'", play)
        self.assertIn("funkin.play.event.CustomSongEvent", adapter)
        self.assertIn("notifySongRetry()", source("source/substates/PauseSubState.hx"))

    def test_shader_sources_declare_bound_uniforms(self):
        for file in ("source/shaders/DinerLighting.hx", "source/states/stages/CampaignLighting.hx"):
            code = source(file)
            fields = re.findall(r"uniform (?:float|vec[234]|sampler2D) (\w+);", code)
            self.assertTrue(fields)
            for name in fields:
                self.assertRegex(code, r"\b" + name + r"\.(?:input|value)\s*=")
            self.assertIn("flixel_texture2D", code)
            self.assertIn("gl_FragColor", code)

    def test_pack_shader_and_dialogue_inventory(self):
        shaders = [p for p in FILES if p.startswith("ui/shaders/") and p.endswith(".frag")]
        self.assertEqual(len(shaders), 18)
        self.assertIn("'/ui/shaders/'", source("source/backend/RuntimeShaderSource.hx"))
        for key in ("senpai", "senpai-pico", "roses", "roses-censored", "roses-pico",
                    "roses-pico-censored", "thorns"):
            self.assertIn(f"gameplay/dialogue/conversations/{key}/{key}.json", FILES)


if __name__ == "__main__":
    unittest.main()

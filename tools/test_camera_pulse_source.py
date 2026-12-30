"""Read-only camera integration contracts. Never starts Haxe, a build or CI."""
from pathlib import Path
import ast
import unittest

ROOT = Path(__file__).resolve().parents[1]
def source(path):
    return (ROOT / path).read_text(encoding="utf-8")

class CameraSourceTests(unittest.TestCase):
    def setUp(self):
        self.play = source("source/states/PlayState.hx")
        self.zoom = source("source/backend/BeatZoom.hx")

    def test_one_periodic_scheduler_after_chart_events(self):
        self.assertEqual(self.play.count("updateCameraBeatPulse();"), 1)
        update = self.play.split("override public function update(elapsed:Float)", 1)[1]
        self.assertLess(update.index("checkEventNote();"), update.index("updateCameraBeatPulse();"))
        for callback, end in [("stepHit", "beatHit"), ("beatHit", "characterBopper"), ("sectionHit", None)]:
            block = self.play.split("override function " + callback + "()", 1)[1]
            if end:
                block = block.split("function " + end + "(", 1)[0]
            self.assertNotIn("camGame.zoom +=", block)
            self.assertNotIn("FlxG.camera.zoom +=", block)
            self.assertNotIn("camHUD.zoom +=", block)
        self.assertNotIn("FlxG.camera.zoom < 1.35", self.play)

    def test_timing_and_bpm_aware_scheduler(self):
        scheduler = self.play.split("function updateCameraBeatPulse()", 1)[1].split("function updateVSliceTransitions", 1)[0]
        self.assertIn("Conductor.getStep(songTime)", scheduler)
        self.assertIn("Conductor.beatToSeconds(boundary / 4)", scheduler)
        self.assertIn("BeatZoom.latestBoundary(previous,step,period,phase)", scheduler)
        self.assertIn("if (step < previous)", scheduler)
        self.assertLess(scheduler.index("if (cameraBopFromChart"), scheduler.index("else if (nativeBeatZoom"))
        self.assertIn("phase = vsliceBop ? vsliceBopOffset * 4 : 0", scheduler)
        self.assertIn("camZoomingInterval", scheduler)

    def test_independent_owned_zoom_and_lifecycle(self):
        self.assertIn("gameBeatPulse:BeatZoomChannel", self.play)
        self.assertIn("hudBeatPulse:BeatZoomChannel", self.play)
        self.assertIn("if(rendered==null || Math.abs(value-rendered)>0.000001) offset=0", self.zoom)
        self.assertIn("output(value-offset,next)", self.zoom)
        self.assertIn("if(strength==0) return value", self.zoom)
        self.assertIn("!paused && !startingSong && !endingSong && !inCutscene && !freezeCamera && !isDead", self.play)
        seek = self.play.split("public function setSongTime", 1)[1].split("public function startNextDialogue", 1)[0]
        self.assertIn("clearCameraPulses();", seek)
        self.assertIn("lastPulseStep = Conductor.getStep", seek)
        self.assertIn("camZooming = false;\n\t\tclearCameraPulses();", self.play)
        self.assertIn("ClientPrefs.data.hudPulseStrength <= 0 ? hudBeatPulse.clear", self.play)
        self.assertIn("ClientPrefs.data.cameraPulseStrength <= 0 ? gameBeatPulse.clear", self.play)

    def test_base_zoom_and_explicit_events(self):
        self.assertIn("gameBeatPulse.shift(camGame.zoom,target-defaultCamZoom)", self.play)
        self.assertIn("gameBeatPulse.followBase(camGame.zoom,defaultCamZoom,seconds,decay)", self.play)
        self.assertIn("gameBeatPulse.shiftIfUnchanged(camGame.zoom,requestedBase-observedCameraBase)", self.play)
        self.assertIn("script writing both camera and base is not shifted twice", source("tools/test_jslice_features.py"))
        self.assertIn("setCameraBaseZoom(z);", self.play)
        self.assertIn("FlxTween.num(defaultCamZoom, target", self.play)
        self.assertIn("addTimedCameraPulse(flValue1,flValue2,strumTime)", self.play)
        self.assertIn("limitPulseHistory(strumTime)", self.play)
        self.assertIn("BeatZoom.eventEnabled(value1,nativeBeatZoom.enabled)", self.play)
        compat = source("source/backend/codename/CodenameCompat.hx")
        self.assertIn("game.addCameraPulse(n(0,0.015),n(0,0.015),true)", compat)

    def test_options_and_runtime_test_fixture(self):
        options = source("source/states/SereinOptionsState.hx")
        legacy = source("source/options/GameplaySettingsSubState.hx")
        for key in ["beatZoom", "beatZoomGame", "beatZoomHUD", "beatZoomInterval", "beatZoomDecay", "cameraBaseZoom"]:
            self.assertIn("'" + key + "'", options)
            self.assertIn("'" + key + "'", legacy)
        self.assertIn("'beatZoomDecay' ? 0.1 : 0", legacy)
        fixture = source("tools/test_jslice_features.py")
        ast.parse(fixture)
        self.assertIn("external zoom write owns framing", fixture)
        self.assertIn("channel response matches 30 and 144 fps", fixture)
        self.assertIn("fractional rates and offsets", fixture)

if __name__ == "__main__":
    unittest.main()

"""Read-only source contracts; not compiled or interactive GUI/game tests."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


def source(path):
    return (ROOT / path).read_text(encoding="utf-8")


class SourceContracts(unittest.TestCase):
    def test_doctor_is_reachable(self):
        menu = source("source/states/editors/MasterEditorMenu.hx")
        fixture = source("tools/test_editors_menu.py")
        self.assertIn("id:'chart-doctor'", menu)
        self.assertIn("case 'chart-doctor': MusicBeatState.switchState(new ChartDoctorState())", menu)
        self.assertIn("'chart-doctor'=>'ChartDoctorState'", fixture)

    def test_doctor_report_only(self):
        model = source("shared/serein/chart/ChartDoctor.hx")
        state = source("source/states/editors/ChartDoctorState.hx")
        self.assertNotIn("sys.io", model)
        self.assertNotIn("FileSystem", model)
        self.assertNotIn("ChartConverter.convert", model)
        self.assertIn("ChartEvents.normalize", model)
        self.assertIn("picker.openJson", state)
        self.assertIn("picker.saveJson(haxe.Json.stringify(result", state)
        self.assertIn("ChartDoctor.MAX_INPUT_BYTES", state)
        self.assertIn("directMenuTouch:Bool = true", state)

    def test_chart_converter_has_state_owned_picker(self):
        code = source("source/states/editors/ChartConverterState.hx")
        self.assertIn("picker = new EditorFilePicker()", code)
        self.assertIn("add(picker)", code)
        self.assertIn("picker.openJson", code)
        self.assertIn("picker.saveBytes", code)
        for obsolete in ["FileReference", "takeResult()", ".serein-converter-export.zip", "pendingKind"]:
            self.assertNotIn(obsolete, code)
        accept = code.split("function acceptText", 1)[1].split("function paste", 1)[0]
        self.assertLess(accept.index("result=null"), accept.index("ChartConverter.parse(text)"))
        self.assertIn("directMenuTouch:Bool = true", code)

    def test_candidate_metadata_separated_from_stable_updates(self):
        engine = source("source/backend/EngineInfo.hx")
        self.assertIn("RELEASE_CHANNEL:String = 'candidate'", engine)
        self.assertIn("/refs/heads/main/docs/", engine)
        self.assertNotIn("/refs/heads/work/", engine)
        self.assertIn("REPOSITORY_SLUG", engine)


if __name__ == "__main__":
    unittest.main()

#!/usr/bin/env python3
"""Exercise the actual production perspective gate without graphics libraries."""
from pathlib import Path
import tempfile
import subprocess

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT / "source/backend/SereinPerspective3D.hx").read_text()
start = source.index("public static function shouldCreate(")
end = source.index(";", start) + 1
gate = source[start:end]
playstate = (ROOT / "source/states/PlayState.hx").read_text()
assert "SereinPerspective3D.shouldCreate(ClientPrefs.data.serein3DMode, Reflect.field(stageData, 'perspectiveFloor'))" in playstate
assert "if (ClientPrefs.data.serein3DMode)" not in playstate
with tempfile.TemporaryDirectory(prefix="serein-perspective-") as directory:
    path = Path(directory)
    (path / "PerspectiveTests.hx").write_text("""
class PerspectiveTests {
    """ + gate + """
    static function check(ok:Bool, label:String):Void {
        if (!ok) throw label;
    }
    static function main():Void {
        check(!shouldCreate(true, null), "ordinary legacy stage remains unchanged");
        check(!shouldCreate(true, false), "explicitly disabled stage");
        check(!shouldCreate(false, true), "player disabled the effect");
        check(shouldCreate(true, true), "authored opt-in and player permission");
        check(!shouldCreate(true, "true"), "string is not a Boolean opt-in");
        check(!shouldCreate(true, 1), "number is not a Boolean opt-in");
        Sys.println("PASS: six perspective policy checks");
    }
}
""")
    subprocess.run(["haxe", "-cp", str(path), "-main", "PerspectiveTests", "--interp"], check=True)

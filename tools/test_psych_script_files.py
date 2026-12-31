#!/usr/bin/env python3
"""Exercise the actual Psych extension registry, without graphics dependencies."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r"""
import backend.PsychScriptFiles as S;
class PsychScriptTests {
    static var count = 0;
    static function check(ok:Bool, reason:String):Void {
        if (!ok) throw reason;
        count++;
    }
    static function main():Void {
        for (name in ["script.hx","script.HX","script.hscript","script.sscript","script.SSCRIPT24","script.hscript270"])
            check(S.supported(name), "discover " + name);
        for (name in [null,"script.lua","script.hx.bak","script.hsc","script.hsx","script.txt","script"])
            check(!S.supported(name), "not a supported Psych runtime " + name);
        #if HSCRIPT_ALLOWED
        var expected = ["custom_events/Camera.hscript","custom_events/Camera.sscript"];
        #if SEREIN_SSCRIPT24
        expected.push("custom_events/Camera.sscript24");
        #end
        #if SEREIN_HSCRIPT270
        expected.push("custom_events/Camera.hscript270");
        #end
        check(S.alternatives("custom_events/Camera.hx").join("|") == expected.join("|"),
            "implicit HX lookup preserves enabled interpreters in priority order");
        check(S.alternatives("data/SONG.HX")[0] == "data/SONG.hscript", "uppercase HX suffix");
        #else
        check(!S.available("script.hx") && S.alternatives("script.hx").length==0, "disabled runtime");
        #end
        for (name in ["script.sscript","script.sscript24","script.hscript270","script.hscript",null])
            check(S.alternatives(name).length == 0, "explicit runtime is not silently replaced");
        Sys.println("PASS: " + count + " Psych script file checks");
    }
}
"""
if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="serein-psych-scripts-") as temp:
        dest = Path(temp)
        package = dest / "backend"
        package.mkdir()
        shutil.copy2(ROOT / "source/backend/PsychScriptFiles.hx", package / "PsychScriptFiles.hx")
        (dest / "PsychScriptTests.hx").write_text(HARNESS, encoding="utf-8")
        for flags in ([], ["HSCRIPT_ALLOWED"], ["HSCRIPT_ALLOWED","SEREIN_SSCRIPT24","SEREIN_HSCRIPT270"]):
            defines = [arg for flag in flags for arg in ("-D",flag)]
            subprocess.run(["haxe", "-cp", str(dest), *defines, "-main", "PsychScriptTests", "--interp"], check=True)

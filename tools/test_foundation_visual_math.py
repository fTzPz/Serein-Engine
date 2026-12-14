#!/usr/bin/env python3
"""Run the production menu/HUD display math without native graphics."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r"""
import backend.ui.FoundationVisualMath as M;

class FoundationVisualTests {
    static var count = 0;
    static function check(ok:Bool, message:String):Void {
        if (!ok) throw message;
        count++;
    }
    static function near(a:Float, b:Float):Bool return Math.abs(a-b) < 0.00001;
    static function main():Void {
        check(M.percent(1,0,2)==50, "initial health at half bar");
        check(M.percent(-1,0,2)==0 && M.percent(3,0,2)==100, "health clamped");
        check(M.percent(1,1,1)==null && M.percent(Math.NaN,0,2)==null, "invalid inputs");
        check(near(M.smooth(50,40,1.0/60),49), "preserve 60 Hz native smoothing");
        check(near(M.smooth(50,40,0),50), "no time no movement");
        var reference = M.smooth(50,40,1);
        for (rate in [30,60,90,120,144,240]) {
            var value:Float=50;
            for (i in 0...rate) value=M.smooth(value,40,1.0/rate);
            check(near(value, reference), "rate-independent smoothing "+rate);
        }
        check(near(M.dividedPercent(52.79,100),52), "legacy 100 divisions");
        check(near(M.dividedPercent(52.79,100000),52.79), "high-resolution custom HUD");
        check(M.dividedPercent(-1,100)==0 && M.dividedPercent(101,100)==100,"division clamps");
        check(M.dividedPercent(52.79,0)==52, "invalid division fallback");
        for (i in 0...M.BAND_COUNT) {
            var start = i%2==0 ? -1280 : 1280;
            check(M.wipeOffset(i,0,1280)==start, "band starts offscreen");
            check(Math.abs(M.wipeOffset(i,0.2,1280))<=1280, "offset bounded");
            check(near(M.wipeOffset(i,1,1280),0), "band covers screen");
        }
        check(!M.wipeComplete(0.38) && M.wipeComplete(0.4), "wait for final band");
        for (i in 0...M.BAND_COUNT) {
            var extent = i%2==0 ? 1280 : 720;
            check(near(M.menuBandOffset(i,M.wipeDuration(),extent,false),0),"cover fully opaque");
            check(near(M.menuBandOffset(i,0,extent,true),0),"reveal starts exactly at cover");
            check(near(M.menuBandOffset(i,M.wipeDuration(),extent,true),M.wipeOffset(i,0,extent)),"reveal fully offscreen");
        }
        Sys.println("PASS: "+count+" foundation display math checks");
    }
}
"""

if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="serein-foundation-") as temp:
        path=Path(temp)
        package = path/"backend/ui"
        package.mkdir(parents=True)
        shutil.copy2(ROOT/"source/backend/ui/FoundationVisualMath.hx", package/"FoundationVisualMath.hx")
        (path/"FoundationVisualTests.hx").write_text(HARNESS, encoding="utf-8")
        subprocess.run(["haxe","-cp",str(path),"-main","FoundationVisualTests","--interp"],check=True)

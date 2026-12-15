#!/usr/bin/env python3
"""Exercise the actual frame-sampled pointer tracker with Haxe --interp."""
from pathlib import Path
import tempfile, shutil, subprocess
ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''
import mobile.input.LaneTouchTracker;
class LaneTouchTests {
 static var checks=0;
 static function eq(a:Int,b:Int,label:String):Void {
  if(a!=b) throw label+": "+a+" != "+b;
  checks++;
 }
 static function main():Void {
  var t=new LaneTouchTracker();
  eq(t.update([1],[1]),1,"first finger");
  eq(t.update([1],[]),0,"sustained finger does not retrigger");
  eq(t.update([1,2],[2]),1,"second finger while held");
  eq(t.update([2],[]),0,"first finger releases");
  eq(t.update([2,3,3],[3]),1,"duplicate pointer IDs count once");
  eq(t.update([3,4],[]),1,"finger slides into lane");
  eq(t.update([3,4],[4]),1,"reused touch ID with new press");
  eq(t.update([],[]),0,"all fingers released");
  eq(t.update([4],[4]),1,"new press after release");
  t.clear();
  eq(t.update([],[]),0,"modal reset");
  eq(t.update([5,6],[5,6]),2,"two distinct presses in one sample");
  eq(t.update([5,6],[]),0,"no repeated callbacks while held");
  for(i in 0...100) {
   eq(t.update([5,6,100+i],[100+i]),1,"spam entry");
   eq(t.update([5,6],[]),0,"spam release leaves hold");
  }
  Sys.println("PASS: "+checks+" pointer tracker checks");
 }
}
'''
with tempfile.TemporaryDirectory(prefix="serein-touch-") as d:
    p=Path(d)
    package=p/"mobile/input"
    package.mkdir(parents=True)
    shutil.copy2(ROOT/"source/mobile/input/LaneTouchTracker.hx",package)
    (p/"LaneTouchTests.hx").write_text(HARNESS)
    subprocess.run(["haxe","-cp",str(p),"-main","LaneTouchTests","--interp"],check=True)

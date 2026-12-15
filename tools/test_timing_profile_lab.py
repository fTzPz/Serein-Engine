#!/usr/bin/env python3
"""Run the production timing draft model without Flixel."""
from pathlib import Path
import tempfile
import subprocess
import shutil
ROOT=Path(__file__).resolve().parents[1]
HARNESS=r'''
import backend.engine.TimingProfileLab as Lab;
class TimingLabTests {
 static function check(ok:Bool,label:String):Void {if(!ok) throw label;}
 static function main():Void {
  var p=Lab.baseline();
  check(Lab.judge(p,-45)==0 && Lab.judge(p,45)==0,"inclusive boundary");
  check(Lab.judge(p,-46)==1 && Lab.judge(p,90)==1,"next tier");
  check(Lab.judge(p,160)==3 && Lab.judge(p,161)==4,"miss boundary");
  p.early=[30.,60.,100.,140.];p.late=[60.,100.,140.,180.];
  check(Lab.judge(p,-50)==1 && Lab.judge(p,50)==0,"asymmetric timing");
  check(Lab.judge(p,Math.NaN)==4,"non-finite sample");
  var round=Lab.read(Lab.write(p));
  check(round.early[0]==30 && round.late[0]==60,"round trip");
  for(row in Lab.compare(p)) {
   var total=0;for(n in row) total+=n;
   check(total==401,"equal sample population");
  }
  var failed=false;
  p.early=[30.,30.,100.,140.];
  try Lab.write(p) catch(e:Dynamic) failed=true;
  check(failed,"reject nonincreasing windows");
  failed=false;
  try Lab.read('{"schema":1,"name":"x","early":[1,2,3,"4"],"late":[1,2,3,4]}') catch(e:Dynamic) failed=true;
  check(failed,"reject nonnumeric windows");
  failed=false;
  p.early=[30.5,60.,100.,140.];
  try Lab.write(p) catch(e:Dynamic) failed=true;
  check(failed,"reject fractional windows instead of silently rounding imported drafts");
  check(Lab.baseline().early[0]==45,"draft cannot mutate baseline");
  Sys.println("PASS: timing profile draft model");
 }
}
'''
with tempfile.TemporaryDirectory(prefix="serein-engine-lab-") as directory:
    path=Path(directory)
    dest=path/"backend/engine"
    dest.mkdir(parents=True)
    shutil.copy2(ROOT/"source/backend/engine/TimingProfileLab.hx",dest)
    (path/"TimingLabTests.hx").write_text(HARNESS)
    subprocess.run(["haxe","-cp",str(path),"-main","TimingLabTests","--interp"],check=True)

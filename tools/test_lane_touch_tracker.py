#!/usr/bin/env python3
"""Exercise the actual frame-sampled pointer tracker with Haxe --interp."""
from pathlib import Path
import tempfile, shutil, subprocess
ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''
import mobile.input.LaneTouchTracker;
import mobile.input.QuickTapQueue;
import mobile.input.ExtraActionBuffer;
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
  var q=new QuickTapQueue();
  var hits:Array<Int>=[];
  function record(lane:Int,age:Float):Void {
   if(age<0 || age>160) throw 'invalid age';
   hits.push(lane);
  }
  q.begin(3,0,1.0);
  q.flush(1.01,record);
  q.end(3);
  q.flush(1.02,record);
  eq(hits.length,0,"sampled hold must not be replayed");
  q.begin(4,1,1.04);q.begin(5,2,1.05);q.end(5);q.end(4);
  q.flush(1.06,record);
  eq(hits.length,2,"both quick taps");
  eq(hits[0],1,"press order before release order");
  eq(hits[1],2,"second lane");
  q.begin(1,3,2);q.begin(1,-1,2.01);q.end(1);
  q.flush(2.02,record);
  eq(hits.length,2,"recycled ID captured by UI");
  q.begin(1,2,3);q.end(1);q.begin(2,0,3);q.clear();q.end(2);
  q.flush(3.01,record);
  eq(hits.length,2,"pause clears pending and completed taps");
  q.begin(1,2,4);q.end(1);q.flush(4.2,record);
  eq(q.droppedExpired,1,"expired tap accounted");
  for(i in 0...65) {q.begin(i,0,5);q.end(i);}
  q.flush(5.01,record);
  eq(q.droppedOverflow,1,"overflow accounted");
  eq(hits.length,66,"bounded batch, no ghost hits");
  var extras = new ExtraActionBuffer();
  for(id in 0...3) { extras.queue.begin(id,0,10 + id * 0.01); extras.queue.end(id); }
  extras.sample(2,10.05);
  eq(extras.dodge,3,"all three short dodges");
  eq(extras.attack,1,"attack held alongside dodges");
  eq(extras.pressed,3,"both action edges");
  extras.sample(2,10.06);
  eq(extras.released,1,"only the dodge released");
  eq(extras.pressed,0,"held attack does not retrigger");
  extras.sample(0,10.07);
  eq(extras.released,2,"last attack released");
  extras.queue.begin(9,1,11); extras.queue.end(9);
  extras.clear(); extras.sample(0,11.01);
  eq(extras.down,0,"pause clears pending action");
  extras.queue.begin(8,0,12); extras.queue.end(8); extras.sample(0,12.2);
  eq(extras.pressed,0,"expired action dropped");
  Sys.println("PASS: "+checks+" pointer tracker and short tap checks");
 }
}
'''
with tempfile.TemporaryDirectory(prefix="serein-touch-") as d:
    p=Path(d)
    package=p/"mobile/input"
    package.mkdir(parents=True)
    shutil.copy2(ROOT/"source/mobile/input/LaneTouchTracker.hx",package)
    shutil.copy2(ROOT/"source/mobile/input/QuickTapQueue.hx",package)
    shutil.copy2(ROOT/"source/mobile/input/ExtraActionBuffer.hx",package)
    (p/"LaneTouchTests.hx").write_text(HARNESS)
    subprocess.run(["haxe","-cp",str(p),"-main","LaneTouchTests","--interp"],check=True)

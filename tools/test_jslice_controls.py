#!/usr/bin/env python3
"""Exercise production virtual keys and frame/memory statistics without a display."""
from pathlib import Path
import shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='jslice-controls-') as tmp:
    tmp=Path(tmp)
    for name in ['mobile/backend/VirtualKeyboard.hx','debug/PerformanceStats.hx']:
        out=tmp/name;out.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/'source'/name,out)
    (tmp/'Test.hx').write_text('''import mobile.backend.VirtualKeyboard;
import debug.PerformanceStats;
class Test {
 static var checks=0;
 static function ok(v:Bool,s:String){checks++;if(!v)throw s;}
 static function main(){
  var keyboard=new VirtualKeyboard();var events:Array<String>=[];
  var send=function(k:Int,v:Bool)events.push(k+':'+v);
  var d:Map<Int,Bool>=[];VirtualKeyboard.combine(d,88,true);VirtualKeyboard.combine(d,89,true);keyboard.sync(d,send);
  ok(events.length==2 && events.indexOf('88:true')>=0 && events.indexOf('89:true')>=0,'simultaneous X/Y');
  keyboard.sync(d,send);ok(events.length==2,'held buttons do not repeat keyDown');
  d.set(88,false);keyboard.sync(d,send);ok(events.length==3 && events[2]=='88:false','release X preserves held Y');
  keyboard.releaseAll(send);ok(events.length==4 && events[3]=='89:false','focus/state reset releases Y');
  keyboard.releaseAll(send);ok(events.length==4,'reset is idempotent');
  for(order in [false,true]){
   d=[];VirtualKeyboard.combine(d,32,order);VirtualKeyboard.combine(d,32,!order);keyboard.sync(d,send);
   var count=events.length;ok(events[events.length-1]=='32:true','shared mapping uses OR');
   d=[];VirtualKeyboard.combine(d,32,true);VirtualKeyboard.combine(d,32,false);keyboard.sync(d,send);ok(events.length==count,'one shared button released does not release key');
   keyboard.sync([],send);ok(events[events.length-1]=='32:false','unmapped key releases');
  }
  d=[];VirtualKeyboard.combine(d,-1,true);var count=events.length;keyboard.sync(d,send);ok(events.length==count,'invalid mapping ignored');
  var stats=new PerformanceStats();ok(stats.averageMs()==0 && stats.maxMs()==0 && stats.lowFps()==0,'empty stats');
  for(v in [10.0,20.0,1200.0])stats.recordFrame(v);
  ok(stats.averageMs()==410 && stats.maxMs()==1200 && stats.stutters==1,'long stall is retained');
  for(v in [Math.NaN,Math.POSITIVE_INFINITY,0.0,-1.0])stats.recordFrame(v);
  ok(stats.frames.length==3,'invalid frame times ignored');
  for(i in 0...240)stats.recordFrame(5);ok(stats.frames.length==240 && stats.averageMs()==5 && stats.maxMs()==5 && stats.lowFps()==200,'rolling history evicts old stall');
  stats.recordMemory(100);stats.recordMemory(50);stats.recordMemory(Math.NaN);stats.recordMemory(-1);
  ok(stats.memory==50 && stats.memoryPeak==100,'GC current and peak survive collection');
  Sys.println('PASS: '+checks+' X/Y hold, release, shared mapping and performance checks');
 }
}''')
    subprocess.run(['haxe','-cp',str(tmp),'-main','Test','--interp'],cwd=tmp,check=True)

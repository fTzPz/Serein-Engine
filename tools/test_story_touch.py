#!/usr/bin/env python3
"""Check production Story Mode finger gestures, safe hit areas and touch ownership."""
from pathlib import Path
import shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
TEST=r'''import backend.ui.StoryTouchInput as S;
class Test {
 static var n=0;static function ok(v:Bool,m:String){n++;if(!v)throw m;}
 static function main(){
  for(w in [320.0,640.0,960.0,1280.0,1920.0]) for(h in [360.0,720.0]) {
   var buttons=S.buttons(w,h);ok(buttons.length==3,'Back, difficulty and Play replace a directional pad');
   for(b in buttons) {
    ok(b.x>=0 && b.y>=0 && b.x+b.width<=w && b.y+b.height<=h,'buttons remain within the safe viewport');
    ok(S.hit(b.x+b.width/2,b.y+b.height/2,w,h)==b.action,'each action owns its center');
    ok(S.hit(b.x+b.width,b.y+b.height,w,h)!=b.action,'right and bottom edges do not steal adjacent touches');
   }
   for(i in 0...buttons.length)for(j in i+1...buttons.length){var a=buttons[i],b=buttons[j];ok(a.x+a.width<=b.x || b.x+b.width<=a.x,'buttons never overlap');}
  }
  ok(S.hit(600,300,1280,720)=='week','weeks can be scrolled outside the command bar');
  var s=new S();ok(s.begin(4,600,500,'week'),'first finger acquires gesture');
  ok(!s.begin(9,50,50,'back'),'second finger cannot steal it');
  ok(s.move(9,50,10).weeks==0 && s.release(9,50,10,'back')==null,'another finger cannot navigate or activate');
  ok(s.move(4,600,440).weeks==0,'small scrolling motion accumulates');
  ok(s.move(4,600,360).weeks==2,'upward swipe scrolls weeks forward');
  ok(s.move(4,600,360).weeks==0,'stationary held finger cannot repeat scrolling');
  ok(s.move(4,600,500).weeks==-2,'reversing a swipe scrolls back');
  ok(s.release(4,600,500,'week')==null,'a completed swipe never becomes a tap');
  ok(s.pointer==-1,'release clears ownership');
  s.begin(1,640,680,'difficulty');var move=s.move(1,500,680);
  ok(move.difficulty==2 && move.weeks==0,'horizontal difficulty swipe never changes the week');
  ok(s.release(1,500,680,'difficulty')==null,'difficulty swipe does not add an extra tap increment');
  s.begin(1,640,680,'difficulty');ok(s.release(1,643,682,'difficulty')=='difficulty','tapping the difficulty label changes difficulty');
  s.begin(1,1200,680,'play');ok(s.release(1,1201,681,'play')=='play','a direct Play tap starts a selected week');
  s.begin(1,1200,680,'play');ok(s.move(1,1200,100).weeks==0,'dragging Play never scrolls weeks');
  ok(s.release(1,1200,100,'week')==null,'dragging away from Play cannot start a song');
  s.begin(1,20,680,'back');ok(s.release(1,20,680,'back')=='back','Back remains finger accessible');
  s.begin(1,600,500,'week');ok(s.release(1,601,501,'week')=='week','a week tap selects without starting playback');
  s.begin(1,640,680,'difficulty');s.cancel();ok(s.release(1,640,680,'difficulty')==null,'modal/cancel cannot leave a pending tap');
  Sys.println('PASS: '+n+' production Story Mode touch, swipe, difficulty and layout checks');
 }
}'''
with tempfile.TemporaryDirectory(prefix='jslice-story-touch-') as temp:
 p=Path(temp);(p/'backend/ui').mkdir(parents=True)
 shutil.copy2(ROOT/'source/backend/ui/StoryTouchInput.hx',p/'backend/ui/StoryTouchInput.hx')
 (p/'Test.hx').write_text(TEST)
 subprocess.run(['haxe','-cp',str(p),'--run','Test'],check=True)

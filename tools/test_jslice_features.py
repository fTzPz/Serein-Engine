#!/usr/bin/env python3
"""Round-trip native strumline configuration, editor paging, zoom timing and XML controls."""
from pathlib import Path
import shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
TEST=r'''import backend.ChartStrumlines as S;import backend.ChartNoteLane as L;import backend.BeatZoom as B;import backend.BeatZoom.BeatZoomChannel as Channel;import backend.codename.CodenameControlData as C;
class Features {
 static var n=0;static function ok(v:Bool,label:String){n++;if(!v)throw label;}
 static function close(a:Float,b:Float):Bool return Math.abs(a-b)<0.000001;
 static function main(){
  var song:Dynamic=haxe.Json.parse('{"player1":"bf","player2":"dad","gfVersion":"gf","notes":[{"sectionNotes":[[1000,0,0,""],[1000,4,0,""],[1000,8,500,""]]}]}');
  ok(S.list(song).length==0,'legacy charts do not gain configuration during read');
  var i=S.add(song,1);song.jsliceStrumLines[i].characters=['bf-extra','bf-duet'];song.jsliceStrumLines[i].inputPlayer=2;
  var row:Array<Dynamic>=[1000,S.columnStart(i),500,''];song.notes[0].sectionNotes.push(row);
  var restored:Dynamic=haxe.Json.parse(haxe.Json.stringify(song));S.prepareSong(restored);
  ok(restored.jsliceStrumLines.length==4 && restored.jsliceStrumLines[3].characters[1]=='bf-duet','all line actors survive JSON round trip');
  ok(restored.notes[0].sectionNotes.length==4 && restored.notes[0].sectionNotes[3][2]==500,'same-time heads and holds survive round trip');
  ok(S.player(restored.jsliceStrumLines[3])==2 && S.player(restored.jsliceStrumLines[2])==0,'P2 line and automatic GF retain ownership');
  for(id in 0...16) for(direction in 0...4) ok(S.lineForColumn(S.columnStart(id)+direction)==id,'stable line/column round trip');
  for(page in [8,12,16,48]) {
   L.middleStart=page;
   for(c in 0...12)ok(L.toVisual(L.fromVisual(c))==c,'editor page maps clicks back into its own stream');
   ok(L.fromVisual(4)==page && L.isShown(page),'middle grid edits selected line');
   if(page!=8)ok(!L.isShown(8),'GF notes stay stored while another middle line is displayed');
   ok(L.canMoveClipboard([[1000,0,0,''],[1000,4,0,''],[1000,page,500,'']]),'visible clipboard can move on its current page');
   var hidden=page==8 ? 12 : 8;
   var clipboard:Array<Array<Dynamic>>=[[1000,0,0,''],[1000,4,0,''],[1000,hidden,500,'']];
   ok(!L.canMoveClipboard(clipboard),'mixed-page paste keeps original stream IDs instead of using hidden screen coordinates');
   ok(clipboard[2][1]==hidden && clipboard[2][2]==500,'checking clipboard preserves GF/extra stream and hold data');
   for(c in 0...8)ok(L.isShown(c),'primary sides always remain visible');
  }
  L.middleStart=8;
  for(c in 8...64)ok(L.swapSides(c)==c,'swap never moves independent lines');
  ok(S.characters(' gf, bf-duet, ,dad ').join(',')=='gf,bf-duet,dad','editor parses comma separated actors');
  var failed=false;restored.notes[0].sectionNotes[3][1]=124;try S.prepareSong(restored) catch(e:Dynamic)failed=true;
  ok(failed,'bad line reference reports an error');
  var prefs:Dynamic={beatZoom:true,beatZoomGame:0.15,beatZoomHUD:0.015,beatZoomInterval:4,beatZoomDecay:12,cameraBaseZoom:0.5};
  var z=B.config(prefs);ok(z.enabled && z.base==0.5 && z.game==0.15,'fractional base and pulse preferences');
  var a=B.relax(0.65,0.5,1.0,12.0),b=0.65;
  for(i in 0...120)b=B.relax(b,0.5,1/120,12);
  ok(close(a,b),'zoom decay is independent of frame rate');
  ok(close(B.pulse(0.5,0.5,0.15),0.65),'beat pulse is added to the chosen base');
  ok(close(B.relax(0.65,0.5,3,12),0.5),'pulse returns to 0.5 instead of hardcoded 1');
  ok(B.due(0,4) && B.due(8,4) && !B.due(7,4),'beat interval');
  song.jsliceBeatZoom={enabled:false,base:0.7,interval:0};z=B.config(prefs,song);
  ok(!z.enabled && z.base==0.7 && z.interval==1,'chart overrides preferences and invalid interval is bounded');
  var ch=new Channel();
  var v=ch.apply(1.7,0.15);ok(close(v,1.85),'pulse works above legacy absolute 1.35 ceiling');
  v=ch.apply(v,0.15);ok(close(v,1.85),'periodic pulses refresh rather than stack');
  v=ch.shift(v,0.2);ok(close(v,2.05),'authored base changes keep the transient pulse');
  v=ch.clear(v);ok(close(v,1.9),'clearing restores only original framing');
  v=ch.apply(0.5,0.15);v=ch.advance(1.3,1,12);ok(close(v,1.3),'external zoom write owns framing');
  v=ch.apply(0.8,0.15);v=ch.followBase(v,1.2,0.1,8);
  ok(v>0.95 && v<1.35 && close(ch.offset,0.15),'legacy baseline follows new target while pulse remains independent');
  v=ch.clear(v);
  v=ch.shiftIfUnchanged(v,0.2);ok(v>1.0,'default-only script change shifts tracked framing');
  v=ch.shiftIfUnchanged(1.7,0.4);ok(close(v,1.7),'script writing both camera and base is not shifted twice');
  var slow=new Channel(),fast=new Channel();
  var a30=slow.apply(1.1,0.15),a144=fast.apply(1.1,0.15);
  for(i in 0...30)a30=slow.advance(a30,1/30,8);
  for(i in 0...144)a144=fast.advance(a144,1/144,8);
  ok(close(a30,a144),'channel response matches 30 and 144 fps');
  v=ch.apply(0.5,-0.1,true);ok(close(v,0.4) && close(ch.clear(v),0.5),'negative impact relaxes to base');
  v=ch.apply(1.4,0);ok(close(v,1.4),'zero strength does not modify camera framing');
  for(i in 0...50)v=ch.apply(v,0.5,true);
  ok(close(v,2.4),'explicit impacts bounded by transient cap');
  ok(B.latestBoundary(3.9,4.1,4)==4 && B.latestBoundary(4.0,4.1,4)==null,'exact boundaries fire once');
  ok(B.latestBoundary(0,13,4)==12,'hitches select latest boundary, not a stack');
  ok(B.latestBoundary(2.4,2.6,2.5)==2.5 && B.latestBoundary(2.9,3.1,4,1)==3,'fractional rates and offsets');
  ok(B.latestBoundary(8,2,4)==null && B.latestBoundary(1,2,0)==null,'rewind and disabled period');
  ok(!B.eventEnabled(' OFF ',true) && B.eventEnabled('on',false) && !B.eventEnabled('typo',false),'safe event values');
  var controls=C.read('<controls><category name="Gameplay"><control name="dodge" saveName="dodgeAction" menuName="Dodge" keyP1="SPACE, SHIFT" keyP2="NUMPADZERO"/></category></controls>');
  ok(controls.length==1 && controls[0].saveName=='dodgeAction' && controls[0].p1[1]=='SHIFT','Codename XML control attributes and multiple keys');
  ok(controls[0].p2[0]=='NUMPADZERO' && C.action('NOTE_LEFT')=='note_left' && C.action('LEFT')=='ui_left','player 2 and script aliases');
  ok(C.keys(' [A,S] ').join(',')=='A,S','bracketed key values');
  failed=false;try C.read('<controls><control keyP1="A"/></controls>')catch(e:Dynamic)failed=true;ok(failed,'bad XML gives a diagnostic');
  Sys.println('PASS: '+n+' native strumline, editor paging, camera and control format checks');
 }
}'''
with tempfile.TemporaryDirectory(prefix='jslice-features-') as t:
 p=Path(t);(p/'backend/codename').mkdir(parents=True)
 for f in ['ChartStrumlines','ChartNoteLane','BeatZoom']:shutil.copy2(ROOT/f'source/backend/{f}.hx',p/f'backend/{f}.hx')
 shutil.copy2(ROOT/'source/backend/codename/CodenameControlData.hx',p/'backend/codename/CodenameControlData.hx')
 (p/'Features.hx').write_text(TEST)
 subprocess.run(['haxe','-cp',str(p),'--run','Features'],check=True)

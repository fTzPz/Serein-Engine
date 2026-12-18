#!/usr/bin/env python3
"""Behavior checks using the production chart conversion and GF/opponent hit methods.

Graphics, audio and mod hooks are recording doubles. This does not launch the game.
"""
from pathlib import Path
import shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]

def method(source,start,end):
    return source[source.index(start):source.index(end,source.index(start))]

with tempfile.TemporaryDirectory(prefix='jslice-gf-') as tmp:
    tmp=Path(tmp)
    (tmp/'backend/codename').mkdir(parents=True)
    (tmp/'objects').mkdir()
    shutil.copyfile(ROOT/'source/backend/ChartNoteLane.hx',tmp/'backend/ChartNoteLane.hx')
    play=(ROOT/'source/states/PlayState.hx').read_text()
    def extract_function(name):
        start=play.index('function '+name+'(');brace=play.index('{',start);level=1;end=brace+1
        while level:
            if play[end]=='{':level+=1
            elif play[end]=='}':level-=1
            end+=1
        return play[start:end]
    methods=extract_function('gfNoteHit')+'\n'+extract_function('opponentNoteHit')
    convert=method((ROOT/'source/backend/Song.hx').read_text(),'public static function convert(','public static var chartPath:')
    (tmp/'ChartConvert.hx').write_text('import objects.Note; typedef SwagSection={var sectionNotes:Array<Array<Dynamic>>; var sectionBeats:Float; var mustHitSection:Bool;}; class ChartConvert {'+convert+'}')
    (tmp/'objects/Note.hx').write_text('''package objects;
class Note {
 public static var defaultNoteTypes=['','Alt Animation','Hey!','Hurt Note','GF Sing','No Animation'];
 public var noteData=0; public var noteType=''; public var isSustainNote=false;
 public var gfLane=false; public var gfNote=false; public var mustPress=false;
 public var wasGoodHit=false;public var hitHealth=0.023;public var noAnimation=false; public var animSuffix=''; public var codenameLine=-1;
 public var codenameEnableCamZooming=true; public var hitByOpponent=false; public var removed=false;
 public function new(data:Int,gf:Bool=false) {noteData=data;gfLane=gf;gfNote=gf;}
}''')
    (tmp/'backend/codename/CodenameRuntime.hx').write_text('package backend.codename; class CodenameRuntime {public static var hits=0;public static function hit(a:Dynamic,b:Dynamic):Bool {hits++;return false;}}')
    shutil.copyfile(ROOT/'source/backend/PSliceNoteAnimations.hx',tmp/'backend/PSliceNoteAnimations.hx')
    (tmp/'objects/Character.hx').write_text('package objects; typedef Character=Harness.FakeCharacter;')
    (tmp/'backend/GFStrumline.hx').write_text('package backend;class GFStrumline {public static function confirm(a:Dynamic,b:Dynamic):Void{}}')
    editor=(ROOT/'source/states/editors/content/MetaNote.hx').read_text()
    editor_methods=method(editor,'public function new(','public function setStrumTime(')
    (tmp/'EditorNote.hx').write_text('''import objects.Note;
class ChartingState {public static var GRID_COLUMNS_PER_PLAYER=4;public static var GRID_SIZE=40;}
class PlayState {public static var isPixelStage=false;}
class RGBShaderReference {public var parent:Dynamic=null;public function new(a:Dynamic,b:Dynamic){}}
class FakeEditorGraphics {
 public var noteData=0;public var strumTime=0.0;public var mustPress=false;
 public var gfLane=false;public var gfNote=false;public var noteType='';
 public var width=40.0;public var height=40.0;public var rgbShader:Dynamic={parent:null};
 public var animation={play:function(s:String){}};
 public function new(time:Float,data:Int,a:Dynamic,b:Bool,c:Bool){noteData=data;strumTime=time;}
 public function loadNoteAnims():Void{}public function loadPixelNoteAnims():Void{}
 public function updateHitbox():Void{}public function setGraphicSize(a:Float,b:Float=0):Void{}
}
class EditorNote extends FakeEditorGraphics {
 public var chartNoteData=0;public var songData:Array<Dynamic>;
'''+editor_methods+'}')
    p=tmp/'objects/Note.hx'
    p.write_text(p.read_text().replace("public static var defaultNoteTypes", "public static var globalRgbShaders:Array<Dynamic>=[];public static var colArray=['purple','blue','green','red'];public static function initializeGlobalRGBShader(a:Int):Dynamic return null;\n public static var defaultNoteTypes"))
    (tmp/'Harness.hx').write_text('''import objects.Note;
typedef Character=FakeCharacter;
class LuaUtils {public static var Function_Stop='stop';public static var Function_StopHScript='stopH';public static var Function_StopAll='stopAll';}
class Conductor {public static var stepCrochet=125.0;}
class BaseStage {public function new(){} public function opponentNoteHit(note:Note):Void{}}
class FakeCharacter {
 public var history:Array<String>=[];public var holdTimer=1.0;public var specialAnim=false;public var heyTimer=0.0;
 public var animation:{exists:String->Bool};public var current='idle';public var holds=false;
 public function new(){animation={exists:function(s) return holds && s.indexOf('-hold')>=0};}
 public function hasAnimation(s:String):Bool return true;
 public function playAnim(s:String,force:Bool):Void {history.push(s);current=s;}
 public function getAnimationName():String return current;
}
class Harness {
 function setNoteVocalVolume(note:Note,v:Float):Void {vocals.volume=v;}
 public var gf:Character=new Character();public var dad:Character=new Character();public var boyfriend:Character=new Character();public var playOpponent=false;public var opponentDrain=false;public var practiceMode=false;public var health=1.0;public var healthLoss=1.0;public static var OPPONENT_DRAIN_FLOOR=0.1;
 public var hooks:Array<String>=[];public var notes={members:new Array<Note>()};
 public var songName='test';public var camZooming=false;public var playbackRate=1.0;
 public var singAnimations=['singLEFT','singDOWN','singUP','singRIGHT'];
 public var vocals={volume:0.0};public var opponentVocals={length:1};
 public function new(){}
 function callOnLuas(name:String,args:Array<Dynamic>):Dynamic {hooks.push(name);return null;}
 function callOnHScript(name:String,args:Array<Dynamic>):Dynamic {hooks.push(name);return null;}
 function stagesFunc(callback:BaseStage->Void):Void callback(new BaseStage());
 function strumPlayAnim(a:Bool,b:Int,c:Float):Void{}
 function spawnHoldSplashOnNote(n:Note):Void{}
 function invalidateNote(n:Note):Void{n.removed=true;}
 public function hit(n:Note):Void {if(n.gfLane) gfNoteHit(n);else opponentNoteHit(n);}
'''+methods+'}')
    (tmp/'Test.hx').write_text('''import objects.Note;
import backend.ChartNoteLane;
class Test {
 static var checks=0;
 static function ok(v:Bool,s:String){checks++;if(!v)throw s;}
 static function main(){
  // Save/reload both section polarities: GF is absolute and holds retain duration.
  for(must in [false,true]){
   var raw:Dynamic=haxe.Json.parse('{"song":"test","notes":[{"sectionNotes":[[1000,0,0,""],[1000,4,0,""],[1000,8,500,""],[1100,11,250,""]],"mustHitSection":false,"sectionBeats":4}],"events":[],"gfVersion":"gf","format":"psych_v1"}');
   raw.notes[0].mustHitSection=must;
   var restored:Dynamic=haxe.Json.parse(haxe.Json.stringify(raw));
   ok(restored.notes[0].sectionNotes.length==4,'simultaneous rows survive JSON');
   ChartConvert.convert(restored);
   ok(restored.notes[0].sectionNotes[2][1]==8 && restored.notes[0].sectionNotes[3][1]==11,'GF survives conversion regardless of section owner');
   ok(restored.notes[0].sectionNotes[2][2]==500,'GF hold survives save');
  }
  ok(!ChartNoteLane.sameStream(false,false,-1,false,true,-1),'opponent/GF same-time notes are distinct');
  ok(ChartNoteLane.sameStream(false,true,-1,false,true,-1),'real GF duplicate is the same stream');
  ok(!ChartNoteLane.sameStream(true,false,-1,false,false,-1),'player and opponent remain distinct');
  for(i in 0...12){ok(ChartNoteLane.isPlayer(i)==(i<4),'player classification');ok(ChartNoteLane.isGf(i)==(i>=8),'GF classification');}
  for(i in 8...12)ok(ChartNoteLane.swapSides(i)==i,'swap preserves GF columns');
  ok(ChartNoteLane.swapSides(0)==4 && ChartNoteLane.swapSides(7)==3,'swap still exchanges ordinary sides');
  for(i in 8...12){
   var row:Array<Dynamic>=[1000,i,250,''];var editor=new EditorNote(1000,i%4,row);
   ok(editor.chartNoteData==i,'GF add/undo identity retains full chart column');
   editor.changeNoteData(4);ok(!editor.gfLane && !editor.mustPress && row[1]==4,'move GF to opponent changes performer');
   editor.changeNoteData(i);ok(editor.gfLane && editor.gfNote && !editor.mustPress && row[1]==i,'move back to GF restores independent performer');
   row[1]=editor.chartNoteData;ok(row[1]==i,'undo/redo song data retains GF column');
  }
  for(i in 0...12)ok(ChartNoteLane.fromVisual(ChartNoteLane.toVisual(i))==i,'visual mapping round trip');
  for(i in 0...4)ok(ChartNoteLane.toVisual(4+i)<ChartNoteLane.toVisual(8+i) && ChartNoteLane.toVisual(8+i)<ChartNoteLane.toVisual(i),'GF stays between opponent and BF');
  ok(ChartNoteLane.toVisual(-1)==-1 && ChartNoteLane.fromVisual(-1)==-1,'events keep their own column');
  // Execute the real production hit methods with the two possible queue orders.
  for(reverse in [false,true]){
   var h=new Harness();var gf=new Note(2,true);var dad=new Note(2);
   backend.codename.CodenameRuntime.hits=0;
   h.notes.members=[gf,dad];if(reverse){h.hit(dad);h.hit(gf);}else{h.hit(gf);h.hit(dad);}
   ok(backend.codename.CodenameRuntime.hits==1,'opponent hit dispatches Codename once');
   ok(h.gf.history.join(',')=='singUP','GF gets exactly its own simultaneous note');
   ok(h.dad.history.join(',')=='singUP','opponent gets exactly its own simultaneous note');
   ok(gf.removed && dad.removed,'both independent heads consumed');
   ok(h.hooks.filter(function(n)return n=='opponentNoteHit').length==2,'only opponent dispatches opponent hooks');
   ok(h.hooks.filter(function(n)return n=='gfNoteHit').length==2,'GF dispatches its dedicated Lua and HScript hooks');
  }
  var h=new Harness();var n=new Note(0,true);n.noteType='Hey!';h.hit(n);
  ok(h.gf.history.join(',')=='cheer' && h.dad.history.length==0,'GF Hey never animates dad');
  h=new Harness();h.gf=null;n=new Note(1,true);h.hit(n);ok(n.removed && h.dad.history.length==0,'missing GF consumes only GF note');
  h=new Harness();h.gf.holds=true;h.gf.current='singLEFT-hold';n=new Note(0,true);n.isSustainNote=true;h.hit(n);
  ok(h.gf.history.length==0 && h.gf.holdTimer==0,'held GF does not restart active hold');
  h=new Harness();n=new Note(0,true);n.noAnimation=true;h.hit(n);ok(h.gf.history.length==0 && n.removed,'no-animation GF still consumes');
  Sys.println('PASS: '+checks+' GF chart, save/reload, same-time, hook and sustain checks');
 }
}''')
    subprocess.run(['haxe','-cp',str(tmp),'-main','Test','--interp'],cwd=tmp,check=True)

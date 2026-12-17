#!/usr/bin/env python3
"""Run the physical Codename lane runtime against display-free engine doubles."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
FILES={
'import.hx':'''import states.PlayState;import backend.ClientPrefs;import backend.Conductor;import flixel.FlxG;using StringTools;''',
'backend/SongAudio.hx':'package backend;class SongAudio {public static function load(path:String):Dynamic return path;}',
'backend/Controls.hx':'''package backend;class Controls {public static var splitPlayerInputs=false;public static var GAMEPLAY_KEY_NAMES=['note_left','note_down','note_up','note_right'];}''',
'backend/codename/CodenameControls.hx':'''package backend.codename;class CodenameControls {public static var held=false;public static var pushed=false;public function new(p:Int) {} public function getPressed(s:String):Bool return held && s=="note_left";public function getJustPressed(s:String):Bool return pushed && s=="note_left";}''',
'backend/ClientPrefs.hx':'''package backend;class ClientPrefs {public static var data:Dynamic={downScroll:false};}''',
'backend/Conductor.hx':'''package backend;class Conductor {public static var stepCrochet:Float=125;}''',
'flixel/FlxG.hx':'''package flixel;class FlxG {public static var width=1280;public static var height=720;public static var sound:Dynamic={list:new flixel.group.FlxGroup.FlxTypedGroup<flixel.sound.FlxSound>()};}''',
'flixel/group/FlxGroup.hx':'''package flixel.group;
class FlxTypedGroup<T> {
 public var members:Array<T>=[];public var length(get,never):Int;function get_length():Int return members.length;
 public function new() {} public function remove(v:T):Void members.remove(v);public function add(v:T):T {members.push(v);return v;}
}''',
'flixel/sound/FlxSound.hx':'''package flixel.sound;
class FlxSound {public var playing=false;public var time:Float=0;public var length:Float=5000;public var pitch:Float=1;public var destroyed=false;
 public function new() {} public function loadEmbedded(s:Dynamic):FlxSound return this;
 public var looped=false;public var volume:Float=1;public function stop():Void playing=false;public function play(force:Bool=false,at:Float=0):Void {time=at;playing=true;}public function pause():Void playing=false;public function destroy():Void {playing=false;destroyed=true;}
}''',
'flash/media/Sound.hx':'''package flash.media;class Sound {public static function fromFile(p:String):Dynamic return p;}''',
'objects/Character.hx':'''package objects;
class Point {
 public var x:Float;public var y:Float;
 public function new(v:Float=0) {x=y=v;}
 public function set(a:Float,b:Float):Void {x=a;y=b;}
}
class Character {
 public var alpha:Float=1;public var angle:Float=0;public var flipX=false;
 public var scale=new Point(1);public var cameraOffset=new Point();public var scrollFactor=new Point(1);
 public var x:Float;public var y:Float;public var positionArray:Array<Float>=[10,20];public var visible=true;public var curCharacter:String;
 public var singDuration=4.0;public var stunned=false;public var specialAnim=false;public var heyTimer:Float=0;public var holdTimer:Float=0;public var danceEveryNumBeats=1;public var anim="idle";public var dances=0;
 public function new(x:Float,y:Float,id:String,isPlayer:Bool=false) {this.x=x;this.y=y;curCharacter=id;}
 public function setPosition(x:Float,y:Float):Void {this.x=x;this.y=y;}
 public function hasAnimation(a:String):Bool return true;public function playAnim(a:String,force:Bool):Void anim=a;
 public function getAnimationName():String return anim;public function dance():Void {anim="idle";dances++;}
}''',
'objects/StrumNote.hx':'''package objects;
class StrumNote {
 public var x:Float;public var y:Float;public var scale:Dynamic={x:0.7,y:0.7};public var visible=true;public var alpha:Float=1;public var downScroll=false;public var anim="static";public var resetAnim:Float=0;
 public function new(x:Float,y:Float,d:Int,p:Int) {this.x=x;this.y=y;} public function updateHitbox():Void {}
 public function playAnim(a:String,force:Bool):Void anim=a;
}''',
'objects/Note.hx':'''package objects;class Note {
 public var strumTime=0.0;public var tooLate=false;public var canBeHit=true;public var wasGoodHit=false;public var blockHit=false;public static var swagWidth:Float=112;public var codenameLine:Int=-1;public var noteData=0;public var mustPress=false;public var noAnimation=false;public var noteType="";public var animSuffix="";public var isSustainNote=false;public function new() {}
}''',
'states/PlayState.hx':'''package states;
import objects.Character;import objects.StrumNote;import flixel.group.FlxGroup.FlxTypedGroup;
class SpriteGroup {public var x:Float;public var y:Float;public var members:Array<Character>=[];public function new(x:Float,y:Float) {this.x=x;this.y=y;}public function add(c:Character):Character {members.push(c);return c;}}
class PlayState {
 public var songAudio:Dynamic={mode:"split",directory:"",vocalPaths:function() return ["voices-Player"]};
 public var cpuControlled=false;public var paused=false;public var inCutscene=false;public var generatedMusic=true;public var endingSong=false;public var notes=new FlxTypedGroup<objects.Note>();public function goodNoteHit(n:objects.Note):Void {n.wasGoodHit=true;} public static function sortHitNotes(a:objects.Note,b:objects.Note):Int return a.strumTime<b.strumTime ? -1 : 1;public static var SONG:Dynamic={speed:2};public static var opponentMode=false;public static var coopMode=false;public var playbackRate:Float=1;public var defaultCamZoom:Float=1;
 public var boyfriend=new Character(0,0,"bf",true);public var dad=new Character(0,0,"dad");public var gf=new Character(0,0,"gf");
 public var boyfriendGroup=new SpriteGroup(800,100);public var dadGroup=new SpriteGroup(100,100);public var gfGroup=new SpriteGroup(400,130);
 public var gfStrums=new FlxTypedGroup<StrumNote>();public var playerStrums=new FlxTypedGroup<StrumNote>();public var opponentStrums=new FlxTypedGroup<StrumNote>();public var strumLineNotes=new FlxTypedGroup<StrumNote>();
 public var singAnimations:Array<String>=["singLEFT","singDOWN","singUP","singRIGHT"];public function new() {}
}''',
'backend/codename/CodenameCompat.hx':'''package backend.codename;
class CodenameCompat {
 public static var active=true;public static var chart:Dynamic;public static var audioLookups=0;
 public static function resetCamera(zoom:Float):Void {}
 public static function audioPath(k:String,p:String):String {audioLookups++;if(!active) throw "Codename audio used for a Psych song";return "voices-"+p;}
 public static function lineAudioPath(i:Int):String return chart.strumLines[i].vocalsSuffix=="Player" ? "voices-Player" : "voices-extra";
}''',
'RuntimeTests.hx':'''import backend.codename.CodenameRuntime as R;import backend.codename.CodenameCompat as C;import objects.Note;
class RuntimeTests {
 static var count=0;static function check(b:Bool,m:String):Void {if(!b) throw m;count++;}
 static function main():Void {
  var g=new PlayState();C.chart={strumLines:[{type:0,characters:["dad"],notes:[]},{type:1,characters:["bf"],notes:[],vocalsSuffix:"Player"},{type:2,characters:["extra","duet"],notes:[],position:"third",strumPos:[256,80],strumScale:0.5,strumSpacing:2,scrollSpeed:3,vocalsSuffix:"Third"},{type:0,characters:["fourth"],notes:[],visible:false}]};
  var stage=backend.codename.CodenameData.stage('<stage><character name="third" x="1200" y="300"/><character name="duet" x="33" y="65" alpha="0" scale="1.5" camxoffset="81"/></stage>',C.chart);
  R.setup(g,stage);
  var du=R.lines[2].characters[1];
  check(du.x==43 && du.y==85 && du.alpha==0 && du.scale.y==1.5 && du.cameraOffset.x==81,"named actor placement overrides line and preserves explicit zero alpha");
  check(R.lines.length==4,"all native lines exist");check(R.lines[2].characters.length==2,"duet characters retained");
  check(R.lines[0].characters[0]==g.dad && R.lines[1].characters[0]==g.boyfriend,"primary character aliases retained");
  check(R.lines[2].characters[0]==g.gf && R.lines[3].characters[0]!=g.dad,"first additional actor has GF alias; next opponent stays distinct");
  check(R.lines[2].characters[0].x==1210 && R.lines[2].characters[0].y==320,"named XML placement plus character offsets");
  check(!R.isPlayerLine(0,false) && R.isPlayerLine(1,false),"normal player lane selection");
  PlayState.opponentMode=true;
  check(R.isPlayerLine(0,false) && !R.isPlayerLine(1,true),"opponent mode selects opponent notes");
  PlayState.coopMode=true;
  check(R.isPlayerLine(0,false) && R.isPlayerLine(1,false),"combined mode selects both playable sides");
  check(!R.isPlayerLine(2,true),"spectator notes stay automatic in every mode");
  PlayState.coopMode=PlayState.opponentMode=false;
  R.applyStrums(g);check(g.strumLineNotes.length==16,"four receptors per line");
  check(R.lines[2].strums.members[0].x==256 && R.lines[2].strums.members[1].x==368,"absolute X and spacing multiplier");
  check(R.lines[2].strums.members[0].y==80,"absolute Y");check(R.lines[2].strums.members[0].scale.x==0.35,"scale preserves base note scale");
  check(!R.lines[3].strums.members[0].visible,"hidden line receptors");
  var a=new Note();a.codenameLine=0;var b=new Note();b.codenameLine=2;
  check(R.receptor(g,a)!=R.receptor(g,b),"same-key simultaneous CPU notes use separate receptors");
  check(R.scrollRatio(g,b)==1.5,"independent line speed");
  R.hit(g,b);check(g.dad.anim=="idle" && g.boyfriend.anim=="idle","extra CPU hit leaves primary actors alone");
  check(R.lines[2].characters[0].anim=="singLEFT" && R.lines[2].characters[1].anim=="singLEFT","duet actors both sing");
  check(R.lines[2].strums.members[0].anim=="confirm" && R.lines[0].strums.members[0].anim=="static","only originating receptor flashes");
  b.noAnimation=true;b.noteData=1;R.hit(g,b);check(R.lines[2].characters[0].anim=="singLEFT","script cancelAnim honored");
  R.lines[3].visible=true;check(R.lines[3].strums.members[0].visible,"live visibility updates receptors");
  R.beat(2);check(R.lines[3].characters[0].dances==1,"extra idle actor dances");
  R.loadAudio(g);check(R.extraVocals.length==1,"extra vocal stem loaded once; primary not duplicated");
  var sound=R.extraVocals[0];g.playbackRate=1.5;R.syncAudio(g,1500,true);check(sound.playing && sound.time==1500 && sound.pitch==1.5,"extra stems follow seek and rate");
  R.pauseAudio();check(!sound.playing,"pause includes extra stems");R.clear();check(sound.destroyed && R.lines.length==0,"state destruction releases lanes and audio");
  var lookups=C.audioLookups;C.active=false;C.chart=null;PlayState.SONG={speed:2,needsVoices:true};
  R.loadAudio(g);check(C.audioLookups==lookups && R.extraVocals.length==0,"ordinary Psych song never resolves native Codename audio");
  C.active=true;R.loadAudio(g);check(C.audioLookups==lookups,"wrapped Psych chart without native lines has no extra vocal loader");
  C.active=false;C.chart=null;
  PlayState.SONG={speed:2,notes:[],player1:"bf",player2:"dad",gfVersion:"gf"};
  var id=backend.ChartStrumlines.add(PlayState.SONG,1);
  PlayState.SONG.jsliceStrumLines[id].characters=["duet-bf","other-bf"];
  PlayState.SONG.jsliceStrumLines[id].inputPlayer=2;
  var second=backend.ChartStrumlines.add(PlayState.SONG,0);
  PlayState.SONG.jsliceStrumLines[second].inputPlayer=2;
  g=new PlayState();R.setup(g,{});R.applyStrums(g);
  check(R.lines.length==5 && R.lines[id].characters.length==2,"Psych charts have native extra lines and multiple actors");
  check(R.inputPlayer(id)==2 && !R.isPlayerLine(2,true),"P2 and CPU GF remain distinct");
  check(backend.Controls.splitPlayerInputs,"second player splits keyboard inputs");
  var p1=new Note();p1.mustPress=true;p1.codenameLine=1;
  var p2=new Note();p2.mustPress=true;p2.codenameLine=id;
  var other=new Note();other.mustPress=true;other.codenameLine=second;
  g.notes.add(p1);g.notes.add(p2);g.notes.add(other);
  backend.codename.CodenameControls.pushed=true;R.updateInputs(g);
  check(!p1.wasGoodHit && p2.wasGoodHit && other.wasGoodHit,"one P2 input hits simultaneous P2 lines without consuming P1");
  backend.codename.CodenameControls.held=true;
  check(R.held(p2,false) && !R.held(p1,false),"sustain ownership follows its line");
  R.hit(g,p2);check(R.lines[id].characters[0].getAnimationName()=="singLEFT" && R.lines[id].characters[1].getAnimationName()=="singLEFT","native player duet animates both assigned actors");
  check(g.boyfriend.getAnimationName()=="idle" && g.dad.getAnimationName()=="idle","extra line never animates default actors");
  R.clear();check(!backend.Controls.splitPlayerInputs,"leaving native lines restores ordinary input");
  Sys.println("PASS: "+count+" actual Codename/J-slice lane runtime checks");
 }
}'''
}
if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='psych-codename-runtime-') as temp:
        dest=Path(temp)
        for name,text in FILES.items():
            p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(text)
        shutil.copy2(ROOT/'source/backend/SongAudioPlayback.hx',dest/'backend/SongAudioPlayback.hx')
        shutil.copy2(ROOT/'source/backend/ChartStrumlines.hx',dest/'backend/ChartStrumlines.hx')
        for name in ['CodenameRuntime.hx','CodenameData.hx']:
            shutil.copy2(ROOT/'source/backend/codename'/name,dest/'backend/codename'/name)
        subprocess.run(['haxe','-cp',str(dest),'--macro',"allowPackage('flash')",'-D','FLX_PITCH','--run','RuntimeTests'],check=True)

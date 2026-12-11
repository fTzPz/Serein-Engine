#!/usr/bin/env python3
"""Execute actual CodenameScript callbacks using hscript-improved and display-free state doubles."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
FILES={
'backend/ClientPrefs.hx':'''package backend;
class TestSave { public var legacyModCompatibility:Bool=true;public var modcharts:Bool=true;public function new() {} }
class ClientPrefs { public static var data=new TestSave(); }
''',
'import.hx':'''import states.PlayState;
import sys.FileSystem;
import sys.io.File;
import FlxColor;
''',
'FlxColor.hx':'''class FlxColor { public static var RED:Int=0xFF0000; }''',
'psychlua/LuaUtils.hx':'''package psychlua;
class LuaUtils { public static var Function_Stop:String="stop"; }
''',
'backend/codename/CodenameBindings.hx':'''package backend.codename;
class CodenameBindings {
 public static function currentState():Dynamic return PlayState.instance;
 public static function currentGame():PlayState return PlayState.instance;
 public static function prepare(script:CodenameScript):Void {var defaults:Map<String,Dynamic>=["Std"=>Std,"Math"=>Math,"Reflect"=>Reflect,"StringTools"=>StringTools,"Type"=>Type,"PlayState"=>PlayState];for(k=>v in defaults) script.set(k,v);}
 public static function importAlias(path:String):Dynamic return path=="funkin.game.PlayState" ? PlayState : path.indexOf("funkin.backend.scripting.events.")==0 ? backend.codename.CodenameScript.CodenameEvent : null;
 public static function report(path:String,call:String,error:Dynamic):Void {CodenameCompat.lastError=Std.string(error);PlayState.instance.errors.push(Std.string(error));}
}
''',
'backend/codename/CodenameScripting.hx':'''package backend.codename;
class CodenameScripting {
 public static var staticVariables:Map<String,Dynamic>=[];public static var stage:Dynamic;
 public static function prepare(name:String,args:Array<Dynamic>,game:PlayState):Dynamic return ScriptTests.prepare(name,args,game);
 public static function applyEvent(event:backend.codename.CodenameScript.CodenameEvent):Void {if(event!=null && event.note!=null) {event.note.hitHealth=event.healthGain;if(event.animCancelled) event.note.noAnimation=true;}}
}
''',
'backend/codename/CodenameStage.hx':'''package backend.codename;
class CodenameStage {public function new(game:PlayState) {} }
''',
'backend/codename/CodenameModAssets.hx':'''package backend.codename;
class CodenameModAssets {public static function script(path:String):String return null;}
''',
'backend/codename/CodenameCompat.hx':'''package backend.codename;
class CodenameCompat {
 public static var activeRoot:String;
 public static var difficulty:String="normal";
 public static var cameraTarget:Int=0;
 public static var scriptLines:backend.codename.CodenameScript.CodenameLines;
 public static var lastError:String="";
 public static var chart:Dynamic={meta:{bpm:120},strumLines:[{type:0,characters:["dad"]},{type:1,characters:["bf"]},{type:2,characters:["gf"]}]};
 public static function lineInfo(id:Int):Dynamic return null;
 public static function allCharacters(game:PlayState):Array<objects.Character> return [game.gf,game.dad,game.boyfriend];
 public static function lineCharacters(game:PlayState,id:Int,role:Int):Array<objects.Character> return [role==1 ? game.boyfriend : role==0 ? game.dad : game.gf];
 public static function lineStrums(game:PlayState,id:Int,role:Int):Array<objects.StrumNote> return role==1 ? game.playerStrums.members : role==0 ? game.opponentStrums.members : [];
 public static function assetPath(path:String):String return activeRoot+"/"+path;
}
''',
'backend/codename/CodenamePaths.hx':'''package backend.codename;
class CodenamePaths {}
class CodenameAssets {}
class CodenameConductor {}
class CodenameOptions {}
class CodenameUtil {}
class CodenameSprite {}
''',
'backend/codename/CodenameEngineMain.hx':'''package backend.codename;
class CodenameEngineMain {public static function capture():Void {}}
''',
'funkin/backend/utils/WindowUtils.hx':'''package funkin.backend.utils;
class WindowUtils {public static function init():Void {} public static function reset():Void {}}
''',
'objects/Character.hx':'''package objects;
class Character { public var curCharacter:String;public var visible:Bool=true;public var alpha:Float=1; public function new(id:String) curCharacter=id; }
''',
'objects/Note.hx':'''package objects;
class Note {
 public var codenameLine:Int=-1;public var noteData:Int=2;public var noteType:String="";public var mustPress:Bool=true;public var hitHealth:Float=0.023;public var noAnimation:Bool=false;
 public function new() {}
}
''',
'objects/StrumNote.hx':'''package objects;
class StrumNote { public var x:Float=0;public var visible:Bool=true;public var alive:Bool=true;public function new() {} }
''',
'states/PlayState.hx':'''package states;
class Group { public var members:Array<objects.StrumNote>=[new objects.StrumNote()];public function new() {} }
@:keep class PlayState {
 public static var instance:PlayState;public static var storyDifficulty:Int=0;
 public var gf=new objects.Character("gf");public var dad=new objects.Character("dad");public var boyfriend=new objects.Character("bf");
 public var playerStrums=new Group();public var opponentStrums=new Group();public var variables:Map<String,Dynamic>=[];
 public var isCameraOnForcedPos:Bool=false;public var defaultCamZoom:Float=0.9;public var health:Float=0.75;public var songSpeed:Float=1;public var songMisses:Int=0;public var ratingPercent:Float=0.9;public var camZoomingMult:Float=1;
 public var curBeat:Int=12;public var curStep:Int=48;public var imports:Array<String>=[];public var errors:Array<String>=[];
 public function new() {}
 public function initHScript(path:String):Void imports.push(path);
 public function addTextToDebug(message:String,color:Int):Void errors.push(message);
}
''',
'ScriptTests.hx':'''import backend.codename.CodenameScript;
import backend.codename.CodenameCompat;
import objects.Note;
@:access(crowplexus.iris.Iris)
class ScriptTests {
 public static function prepare(name:String,?args:Array<Dynamic>,game:PlayState):Dynamic {
  var params:Array<Dynamic>=args==null ? [] : args.copy();var event:backend.codename.CodenameScript.CodenameEvent=null;
  switch(name) {
   case "onBeatHit":params=[game.curBeat];case "onStepHit":params=[game.curStep];
   case "onStartCountdown","onPause","onEndSong":event=new backend.codename.CodenameScript.CodenameEvent();params=[event];
   case "onCountdownTick":event=new backend.codename.CodenameScript.CodenameEvent();event.swagCounter=params[1];params=[event];
   case "goodNoteHitPre","opponentNoteHitPre","goodNoteHit":
    event=new backend.codename.CodenameScript.CodenameEvent();event.note=params[0];event.healthGain=event.note.hitHealth;
    event.strumLine=event.note.codenameLine>=0 ? CodenameCompat.scriptLines.members[event.note.codenameLine] : CodenameCompat.scriptLines.byRole(1);
    event.characters=event.strumLine.characters;params=[event];
   default:
  }
  return {args:params,event:event};
 }
 static var count=0;
 static function check(ok:Bool,message:String):Void { if(!ok) throw message;count++; }
 static function value(script:CodenameScript,name:String):Dynamic return script.callNative("inspect",[name]).returnValue;
 static function main():Void {
  var path=Sys.args()[0];CodenameCompat.activeRoot=haxe.io.Path.directory(path);PlayState.instance=new PlayState();var game=PlayState.instance;
  var script=new CodenameScript(path);script.set("FlxSprite",flixel.FlxSprite);
  check(script.callNative("spriteProbe").returnValue==true,"ordinary sprite missing method resolved through production interpreter");
  var camera=new flixel.FlxCamera();var shader:Dynamic={id:"fixture"};
  check(script.callNative("cameraShaderProbe",[camera,shader]).returnValue==true,"camera addShader uses target-bound filter through actual interpreter");
  check(camera.filters.length==0,"camera removeShader still removes the matching bound filter");
  check(script.hasCallback("onCreate"),"create callback mapping");script.call("onCreate");
  check(game.health==1,"assignment reaches live game state");check(!game.boyfriend.visible,"character shortcut");
  check(!script.interp.variables.exists("health"),"state field does not become stale script variable");
  script.call("onUpdate",[0.25]);check(game.songSpeed==2,"scroll speed alias assignment");check(value(script,"updates")==1,"update callback");
  check(value(script,"localHealth")==4 && game.health==1,"locals preserve scope");
  script.call("onUpdatePost",[0.25]);check(value(script,"posts")==1,"postUpdate callback");
  script.call("onBeatHit");script.call("onStepHit");check(value(script,"seenBeat")==12 && value(script,"seenStep")==48,"beat and step arguments");
  check(value(script,"seenPlayer")==game.boyfriend,"strumline characters");
  check(game.playerStrums.members[0].x==42,"strumline members reference live arrows");
  var note=new Note();var result=script.call("goodNoteHitPre",[note]);
  check(result.returnValue=="stop","cancellable hit event");check(note.noAnimation,"cancel animation event");
  check(note.hitHealth==0.5,"event health change");check(value(script,"playerHits")==1 && value(script,"allHits")==1,"player and general hit hooks");
  script.call("goodNoteHit",[note]);check(value(script,"postHits")==1,"post hit callback");
  var start=script.call("onStartCountdown");check(start.returnValue=="stop","countdown cancellation");
  script.call("onCountdownTick",[null,2]);check(value(script,"countdown")==2,"countdown event");
  script.call("onPause");check(value(script,"pauses")==1,"pause callback");
  script.call("onEndSong");check(value(script,"ends")==1,"song end callback");
  script.call("onDestroy");check(value(script,"destroyed"),"destroy callback");
  check(game.errors.length==0,"supported API produces no errors");
  var script2=new CodenameScript(path);check(script.lines==script2.lines,"scripts share live strumline state");
  note.codenameLine=2;note.mustPress=false;script.call("opponentNoteHitPre",[note]);
  check(value(script,"hitLine")==2 && value(script,"hitActor")==game.gf,"CPU hit uses source additional line");script2.destroy();
  check(script.callNative("healthProbe").returnValue==true,"Collection's strumline health helper mutates live gameplay health");
  script.callNative("unsupported");script.callNative("unsupported");check(game.errors.length==1,"unsupported API is reported once");
  check(!script.hasCallback("unimplemented"),"missing callback ignored");

  Sys.println("PASS: "+count+" actual hscript-improved Codename script checks");script.destroy();
 }
}
''',
'fixture.hx':'''import funkin.game.PlayState;
import funkin.backend.scripting.events.NoteHitEvent;
var updates=0;var posts=0;var playerHits=0;var allHits=0;var postHits=0;var pauses=0;var ends=0;var destroyed=false;
var hitLine=-1;var hitActor=null;var seenBeat=0;var seenStep=0;var seenPlayer=null;var localHealth=0;var countdown=0;
function create() { health += 0.25;boyfriend.visible=false;seenPlayer=strumLines.members[1].characters[0];strumLines.members[1].members[0].x=42; }
function update(elapsed:Float) { updates++;scrollSpeed=2;var health=4;localHealth=health; }
function postUpdate(elapsed:Float) posts++;
function beatHit(beat:Int) seenBeat=beat;
function stepHit(step:Int) seenStep=step;
function onPlayerHit(event:NoteHitEvent) { playerHits++;event.healthGain=0.5;event.cancel(); }
function onNoteHit(event) { allHits++;hitLine=event.strumLine.ID;hitActor=event.characters[0];event.cancelAnim(); }
function onPostNoteHit(event) postHits++;
function onStartCountdown(event) event.cancel();
function onCountdown(event) countdown=event.swagCounter;
function onGamePause(event) pauses++;
function onSongEnd(event) ends++;
function destroy() destroyed=true;
function spriteProbe() {var sprite=new FlxSprite().makeSolid(10,20,0xFFFF0000);return sprite.width==10 && sprite.height==20 && sprite.color==0xFFFF0000;}
function cameraShaderProbe(camera,shader) {camera.addShader(shader);var filter=camera.filters[0];var correct=filter.camera==camera && filter.shader==shader;camera.removeShader(shader);return correct;}
function healthProbe() {var before=health;strumLines.members[1].addHealth(-0.1);return Math.abs(health-before+0.1)<0.000001;}
function unsupported() MissingCodenameClass.run();
function loadExtra() importScript("helper.hscript");
function inspect(name:String) return switch(name) {
 case "hitLine":hitLine;case "hitActor":hitActor;case "updates":updates;case "posts":posts;case "localHealth":localHealth;case "seenBeat":seenBeat;case "seenStep":seenStep;
 case "seenPlayer":seenPlayer;case "playerHits":playerHits;case "allHits":allHits;case "postHits":postHits;
 case "countdown":countdown;case "pauses":pauses;case "ends":ends;case "destroyed":destroyed;default:null;
};
'''
}


FILES.update({
 'backend/codename/CodenameControls.hx': 'package backend.codename;class CodenameControls {public var player:Int;public function new(p:Int=1){player=p;}public function getPressed(s:String):Bool return false;public function getJustPressed(s:String):Bool return false;public function getJustReleased(s:String):Bool return false;}',
 'backend/codename/CodenameRuntime.hx': 'package backend.codename;class CodenameRuntime {public static function inputPlayer(id:Int):Int return id==1 ? 1 : 0;public static function getLine(id:Int):Dynamic return null;}'
})

# Rendering is verified separately by test_codename_shadow_hook.py.
FILES.update({
 'flixel/FlxCamera.hx': 'package flixel;class FlxCamera {public var filters:Array<Dynamic>=[];public function new() {} public function setFilters(value:Array<Dynamic>):Void filters=value;}',
 # Actual filter init/clone and viewport math use pinned classes in
 # test_runtime_shader_camera.py; this double records interpreter routing only.
 'backend/RuntimeShaderFilter.hx': 'package backend;class RuntimeShaderFilter {public var shader:Dynamic;public var camera:Dynamic;public function new(shader:Dynamic,camera:Dynamic) {this.shader=shader;this.camera=camera;}}',
 'flixel/FlxSprite.hx': 'package flixel;class TestScale {public var x:Float=1;public var y:Float=1;public function new() {} public function set(x:Float,y:Float):Void {this.x=x;this.y=y;}}class FlxSprite {public var animation:Dynamic;public var width:Float=0;public var height:Float=0;public var color=0;public var scale=new TestScale();public function new() {} public function makeGraphic(w:Int,h:Int,c:Int,unique:Bool=false,?key:String):FlxSprite {width=w;height=h;color=c;return this;}public function updateHitbox():Void {width=scale.x;height=scale.y;}}',
 'flixel/util/FlxColor.hx': 'package flixel.util;enum abstract FlxColor(Int) from Int to Int {var WHITE=0xFFFFFFFF;}',
 'psychlua/ModchartSprite.hx': 'package psychlua;class ModchartSprite extends flixel.FlxSprite {}'
})

if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='psych-codename-script-tests-') as temp:
        dest=Path(temp)
        for name,text in FILES.items():
            path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
        for name in ['CodenameScript.hx','CodenameScriptSource.hx','CodenameData.hx','CodenameSpriteTools.hx']:
            shutil.copy2(ROOT/'source/backend/codename'/name,dest/'backend/codename'/name)
        shutil.copy2(ROOT/'source/backend/LegacyCompat.hx',dest/'backend/LegacyCompat.hx')
        (dest/'helper.hscript').write_text('')
        subprocess.run(['haxe','-cp',str(dest),'-cp',str(ROOT/'vendor/hscript-improved'),'-D','HSCRIPT_ALLOWED','-D','hscriptPos','--run','ScriptTests',str(dest/'fixture.hx')],cwd=ROOT,check=True)

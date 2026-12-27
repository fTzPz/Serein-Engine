#!/usr/bin/env python3
"""Run real compatibility code with Iris/SScript and a display-free video backend.

This verifies API and lifecycle behavior, not a real decoder or Windows rendering.
"""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FILES = {
"import.hx": """import Core.FlxSprite;
import Core.FlxSpriteGroup;
import Core.FlxG;
import Core.FlxColor;
import Core.FlxMath;
import Core.Controls;
import Core.FlxTimer;
import Core.Scene;import backend.MusicBeatState;
import objects.VideoSprite;
import states.PlayState;
import sys.FileSystem;
import sys.io.File;
import backend.Paths;
import backend.AssetLoader;
import serein.editor.SereinCutsceneIntro;
import backend.ClientPrefs;
import substates.GameOverSubstate;
using StringTools;
""",
"Core.hx": """import lime.app.Event;
class Core {}
class Point { public var x:Float=0;public var y:Float=0;public function new(){}public function set(x:Float=0,y:Float=0):Void{this.x=x;this.y=y;} }
class FlxSprite {
 public var x:Float;public var y:Float;public var width:Float=1;public var height:Float=1;public var alpha:Float=1;
 public var antialiasing:Bool=true;public var cameras:Array<Dynamic>=[];public var scrollFactor=new Point();public var scale=new Point();
 public var destroyed:Int=0;public function new(x:Float=0,y:Float=0){this.x=x;this.y=y;}
 public var graphic:flixel.graphics.FlxGraphic;
 public function makeGraphic(w:Int,h:Int,c:Int):FlxSprite{width=w;height=h;return this;}
 public function loadGraphic(data:Dynamic):FlxSprite{if(data is flixel.graphics.FlxGraphic){graphic=data;data=graphic.bitmap;}width=data.width;height=data.height;return this;}
 public function setPosition(x:Float,y:Float):Void{this.x=x;this.y=y;}public function setGraphicSize(w:Float):Void width=w;public function updateHitbox():Void{}public function screenCenter():Void{}
 public function update(elapsed:Float):Void{}public function destroy():Void{destroyed++;if(graphic!=null && graphic.destroyOnNoUse)graphic.bitmap.dispose();}public function kill():Void{}public function revive():Void{}
 public function replaceColor(a:Int,b:Int):Void{}
}
class FlxSpriteGroup extends FlxSprite {
 public var members:Array<Dynamic>=[];public function new()super();
 public function add(v:Dynamic):Dynamic{members.push(v);return v;}
 public function remove(v:Dynamic):Dynamic{members.remove(v);return v;}
 override public function destroy():Void{for(v in members)v.destroy();members=[];super.destroy();}
}
class Scene { public var members:Array<Dynamic>=[];public var subState:Scene;public function new(){}
 public function add(v:Dynamic):Dynamic{members.push(v);return v;}public function remove(v:Dynamic):Dynamic{members.remove(v);return v;}
}
class Camera { public function new(){}public function snapToTarget():Void{} }
class FlxG {
 public static var state:Dynamic;public static var game=new openfl.display.Bitmap.Container();public static var width:Int=1280;public static var height:Int=720;
 public static var cameras={list:[new Camera()]};public static var camera=new Camera();public static var autoPause:Bool=true;
 public static var signals={focusLost:new Event<Void->Void>(),focusGained:new Event<Void->Void>()};
 public static var sound={muted:false,volume:1.0};public static var log={warn:function(s:String){},error:function(s:String){}};
}
abstract FlxColor(Int) from Int to Int { public static var BLACK:Int=0;public static var WHITE:Int=0xFFFFFF;public static var RED:Int=0xFF0000;public static var YELLOW:Int=0xffff00;public static var TRANSPARENT:Int=0; }
class FlxMath {
 public static function lerp(a:Float,b:Float,r:Float):Float return a+(b-a)*r;
 public static function bound(a:Float,min:Float,max:Float):Float return Math.max(min,Math.min(max,a));
 public static function remapToRange(a:Float,a1:Float,a2:Float,b1:Float,b2:Float):Float return b1+(a-a1)/(a2-a1)*(b2-b1);
}
class Controls { public static var instance=new Controls();public var accept:Bool=false;public function new(){}public function pressed(key:String):Bool return accept; }
class FlxTimer { public static var pending:Array<FlxTimer->Void>=[];public function new(){}
 public function start(time:Float,fn:FlxTimer->Void):FlxTimer{pending.push(fn);return this;}
 public static function tick():Void{var callbacks=pending;pending=[];for(fn in callbacks)fn(new FlxTimer());}
}
""",
"openfl/display/BitmapData.hx": """package openfl.display;
class BitmapData { public var width:Int=1280;public var height:Int=720;public var disposals:Int=0;public function new(){}public function dispose():Void disposals++; }
""",
"flixel/graphics/FlxGraphic.hx": """package flixel.graphics;
class FlxGraphic { public var bitmap:openfl.display.BitmapData;public var destroyOnNoUse:Bool;public function new(){}
 public static function fromBitmapData(data:openfl.display.BitmapData,unique:Bool=false,?key:String,destroy:Bool=true):FlxGraphic{var g=new FlxGraphic();g.bitmap=data;g.destroyOnNoUse=destroy;return g;}
}
""",
"openfl/display/Bitmap.hx": """package openfl.display;
class Bitmap { public var bitmapData:BitmapData;public var parent:Container;public var visible:Bool=true;public function new(){} }
class Container { public var children:Array<Bitmap>=[];public function new(){}
 public function addChild(v:Bitmap):Void{children.push(v);v.parent=this;}
 public function removeChild(v:Bitmap):Void{children.remove(v);v.parent=null;}
}
""",
"hxvlc/openfl/Video.hx": """package hxvlc.openfl;
import lime.app.Event;import haxe.Int64;
class Video extends openfl.display.Bitmap {
 public static var nextLoad:Bool=true;public static var nextPlay:Bool=true;
 public var forceRendering:Bool=false;public var isPlaying:Bool=false;public var isSeekable:Bool=true;public var canPause:Bool=true;
 public var time:Int64=Int64.ofInt(0);public var duration:Int64=Int64.ofInt(1234);public var length:Int64=Int64.ofInt(1234);
 public var position:Float=0;public var rate:Float=1;public var volume:Float=1.0;public var mrl:String='';public var disposals:Int=0;public var options:Array<String>;
 public var onOpening=new Event<Void->Void>();public var onPlaying=new Event<Void->Void>();public var onStopped=new Event<Void->Void>();
 public var onPaused=new Event<Void->Void>();public var onEndReached=new Event<Void->Void>();public var onFormatSetup=new Event<Void->Void>();
 public var onEncounteredError=new Event<String->Void>();public var onMediaChanged=new Event<Dynamic->Void>();
 public function new(smoothing:Bool=true){super();bitmapData=new openfl.display.BitmapData();}
 public function load(path:String,?options:Array<String>):Bool{mrl=path;this.options=options;if(nextLoad)onFormatSetup.dispatch();return nextLoad;}
 public function play():Bool{isPlaying=nextPlay;return nextPlay;}public function stop():Void isPlaying=false;
 public function pause():Void isPlaying=false;public function resume():Void isPlaying=true;public function togglePaused():Void isPlaying=!isPlaying;
 public function dispose():Void{disposals++;isPlaying=false;bitmapData.dispose();}
}
""",
"hxvlc/flixel/FlxVideoSprite.hx": """package hxvlc.flixel;
class FlxVideoSprite extends FlxSprite {
 public static var throwOnNew=false;public var bitmap:hxvlc.openfl.Video;public function new(){super();if(throwOnNew)throw "decoder unavailable";bitmap=new hxvlc.openfl.Video();}
 public function load(path:String,?options:Array<String>):Bool return bitmap.load(path,options);
 public function play():Bool return bitmap.play();public function pause():Void bitmap.pause();public function resume():Void bitmap.resume();
 override public function destroy():Void{bitmap.dispose();super.destroy();}
}
""",
"flixel/addons/display/FlxPieDial.hx": """package flixel.addons.display;
class FlxPieDial extends FlxSprite { public var amount:Float=0;public function new(x:Float,y:Float,a:Int,b:Int,c:Int,d:Bool,e:Int)super(x,y); }
""",
"backend/ClientPrefs.hx": """package backend;
class Save { public var antialiasing:Bool=true;public var legacyModCompatibility:Bool=true;public var modcharts:Bool=true;public function new(){} }
class ClientPrefs { public static var data=new Save(); }
""",
"backend/Paths.hx": """package backend;
class Paths {
 public static var folder:String;
 public static function video(name:String):String return folder+'/'+SereinCutsceneIntro.fileName(name);
 public static function json(name:String):String return folder+'/'+name+'.json';
}
""",
"backend/AssetLoader.hx": """package backend;
enum abstract TestAssetType(Int) {var BINARY = 0;}
class AssetLoader {
 public static function loadText(path:String):String return FileSystem.exists(path)?File.getContent(path):null;
 public static function exists(path:String,type:TestAssetType):Bool return FileSystem.exists(path);
}
""",
"substates/GameOverSubstate.hx": """package substates;
class GameOverSubstate extends Scene { public static var instance:GameOverSubstate;public function new()super(); }
""",
"psychlua/HScript.hx": """package psychlua;
import crowplexus.iris.Iris;import crowplexus.iris.IrisConfig;
class HScript extends Iris {
 public static final scriptDiagnostics = new serein.scripting.ScriptDiagnostics();
 public var filePath:String;public var origin:String;public var returnValue:Dynamic;
 public var variables(get,never):Map<String,Dynamic>;function get_variables():Map<String,Dynamic> return interp.variables;
 public function new(?parent:Dynamic,?file:String,?vars:Dynamic,manual:Bool=false){
  super(file==null?'':file,new IrisConfig(file,false,false));filePath=file;
  var custom=new CustomInterp();custom.parentInstance=FlxG.state;interp=custom;preset();
  backend.LegacyCompat.prepareSScript();set('game',FlxG.state);set('Paths',Paths);set('this',this);
  if(!manual)execute();
 }
}
""",
"RuntimeTests.hx": """import backend.LegacyCompat;import psychlua.SScriptAdapter;import psychlua.HScript;
import hxcodec.flixel.FlxVideoSprite;import hxvlc.openfl.Video;import tea.SScript;
@:access(states.PlayState)
class RuntimeTests {
 static var count:Int=0;static function check(ok:Bool,message:String):Void{if(!ok)throw message;count++;}
 static function state():PlayState { var s=new PlayState();FlxG.state=s;return s; }
 static function main():Void {
  Paths.folder=Sys.args()[0];var game=state();
  check(LegacyCompat.isHScript('test.HSCRIPT') && LegacyCompat.isHScript('test.sscript'),'script extensions');
  check(!LegacyCompat.isHScript('test.lua'),'Lua remains separate');
  check(LegacyCompat.findHScript(Paths.folder+'/native.hx')==Paths.folder+'/native.sscript','alternate script lookup');
  ClientPrefs.data.modcharts=false;check(!LegacyCompat.shouldLoadScript('mods/x/modchart.sscript'),'SScript modchart preference');ClientPrefs.data.modcharts=true;
  check(LegacyCompat.resolveClass('tea.SScript')==SScript,'SScript class linked');
  check(LegacyCompat.resolveClass('hxCodec.VideoHandler')==hxcodec.openfl.Video,'old capitalized video name');
  check(LegacyCompat.resolveClass('hxcodec.flixel.FlxVideoSprite')==FlxVideoSprite,'modern hxCodec name');
  var old=new SScriptAdapter(Paths.folder+'/native.sscript');check(old.exists('onCreate'),'SScript callback discovery');
  old.call('onCreate');check(game.health==1.25,'SScript can update live game properties');
  check(old.call('onUpdate',[0.25]).returnValue==0.25 && old.call('getTicks').returnValue==1,'SScript callback arguments and captured variables');
  old.set('value',42);check(old.get('value')==42 && old.variables.get('value')==42,'SScript set/get and variables');
  old.call('broken');old.call('broken');check(game.errors.length==1,'SScript failure reported once');
  check(SScript.global.exists(Paths.folder+'/native.sscript'),'native SScript registry');old.destroy();
  check(!SScript.global.exists(Paths.folder+'/native.sscript'),'SScript registry cleanup');
  var rejected=false;try new SScriptAdapter(Paths.folder+'/invalid.sscript') catch(e:Dynamic) rejected=true;
  check(rejected && !SScript.global.exists(Paths.folder+'/invalid.sscript'),'invalid SScript is rejected and cleaned up');
  var nested=new HScript(null,'import tea.SScript; var tea=new SScript("",false,false); tea.doString("function double(value) return value*2;"); function testTea() return tea.call("double",[21]); function cleanup() tea.destroy();');
  var teaCall=nested.call('testTea').returnValue;check(teaCall.succeeded && teaCall.returnValue==42,'native TeaCall API from Iris');nested.call('cleanup');nested.destroy();
  var capitalized=new HScript(null,'import hxCodec.VideoHandler; var handler=new VideoHandler(); function testOld() return handler.playVideo(Paths.video("intro.mp4")); function cleanup() handler.dispose();');
  check(capitalized.call('testOld').returnValue==0,'old hxCodec.VideoHandler import and playVideo');capitalized.call('cleanup');capitalized.destroy();
  var iris=new HScript(null,'import hxcodec.flixel.FlxVideoSprite; var sprite=new FlxVideoSprite(12,34); function playVideo() return sprite.play(Paths.video("intro.mp4"),true); function inspect() return sprite;');
  check(iris.call('playVideo').returnValue==0,'old video snippet executes in real Iris');
  var sprite:FlxVideoSprite=iris.call('inspect').returnValue;
  check(sprite.x==12 && sprite.y==34,'legacy sprite constructor');
  check(sprite.bitmap.native.options[0]=='input-repeat=65545','legacy looping options');
  check(sprite.bitmap.videoWidth==1280 && sprite.bitmap.videoHeight==720,'onTextureSetup size');
  check(sprite.width==1280,'legacy sprite graphic setup');
  FlxG.signals.focusLost.dispatch();check(!sprite.bitmap.isPlaying,'video auto pause');FlxG.signals.focusGained.dispatch();check(sprite.bitmap.isPlaying,'video resumes');
  sprite.pause();FlxG.signals.focusLost.dispatch();FlxG.signals.focusGained.dispatch();check(!sprite.bitmap.isPlaying,'manual pause survives focus change');
  var finishes=0;sprite.finishCallback=function()finishes++;var native=sprite.bitmap.native;
  native.onEndReached.dispatch();native.onEndReached.dispatch();check(finishes==1,'legacy finish callback runs once');
  sprite.destroy();sprite.destroy();check(native.disposals==1,'legacy decoder disposed once');
  check(native.bitmapData.disposals==1,'video bitmap remains owned by decoder');
  check(FlxG.signals.focusLost.__listeners.length==0 && FlxG.signals.focusGained.__listeners.length==0,'focus listeners removed');
  check(sprite.play('intro.mp4')==-1,'destroyed video returns failure');iris.destroy();
  game=state();game.logBeforeDebugGroup('early script error',FlxColor.RED);
  check(backend.Startup.messages.indexOf('early script error')>=0,'script reporting before debug group creation is safe');
  game.luaDebugGroup={members:null};game.logBeforeDebugGroup('late script error',FlxColor.RED);
  check(backend.Startup.messages.indexOf('late script error')>=0,'script reporting after debug group destruction is safe');
  game=state();hxvlc.flixel.FlxVideoSprite.throwOnNew=true;
  check(game.startVideo('intro.mp4')==null,'decoder constructor failure is contained');
  check(!game.inCutscene && game.canPause,'constructor failure restores controls');
  FlxTimer.tick();check(game.starts==1,'constructor failure continues the countdown');
  hxvlc.flixel.FlxVideoSprite.throwOnNew=false;
  game=state();Video.nextLoad=false;
  check(game.startVideo('intro.mp4')==null,'failed video load');check(!game.inCutscene && game.canPause,'failed load restores controls');
  check(game.starts==0,'recovery waits for calling script');FlxTimer.tick();check(game.starts==1,'failed intro continues countdown');Video.nextLoad=true;
  game=state();check(game.startVideo('missing.mp4')==null,'missing video handled');FlxTimer.tick();check(game.starts==1,'missing intro continues');
  game=state();game.endingSong=true;game.startVideo('missing.mp4');FlxTimer.tick();check(game.ends==1,'missing outro ends song');
  game=state();game.startVideo('missing.mp4',true);FlxTimer.tick();check(game.starts==0,'missing midsong video does not restart song');
  game=state();Video.nextPlay=false;check(game.startVideo('intro.mp4')==null,'failed video play');FlxTimer.tick();check(game.starts==1,'failed play recovers');Video.nextPlay=true;
  game=state();var cutscene=game.startVideo('intro.mp4');native=cutscene.videoSprite.bitmap;
  native.onEncounteredError.dispatch('bad codec');check(game.videoCutscene==null && game.starts==1,'decode error completes cutscene');
  native.onEndReached.dispatch();check(game.starts==1,'late end event cannot finish twice');
  game=state();cutscene=game.startVideo('intro.mp4',true);native=cutscene.videoSprite.bitmap;
  native.onEndReached.dispatch();check(game.videoCutscene==null && game.starts==0,'finished midsong video clears reference without restarting');
  game=state();cutscene=game.startVideo('intro.mp4',true);native=cutscene.videoSprite.bitmap;
  native.onEncounteredError.dispatch('bad codec');check(game.videoCutscene==null && game.starts==0,'failed midsong decoder clears reference without restarting');
  game=state();cutscene=game.startVideo('intro.mp4',false,true,true);native=cutscene.videoSprite.bitmap;
  cutscene.holdingTime=1;Controls.instance.accept=true;cutscene.update(0);Controls.instance.accept=false;
  check(game.videoCutscene==null && game.starts==1,'looping video can be skipped');check(native.disposals==1,'skipped video disposed once');
  cutscene.destroy();check(native.disposals==1,'repeat destroy after skip');
  game=state();PlayState.isStoryMode=false;
  check(!game.trySereinVideoIntro(),'story-only per-song intro is skipped in Freeplay');
  PlayState.isStoryMode=true;
  check(game.trySereinVideoIntro() && game.videoCutscene.loaded,'configured song intro starts in Story Mode');
  check(!game.videoCutscene.canSkipFromPause(),'configured skip permission applies to playback');
  game.videoCutscene.videoSprite.bitmap.onEndReached.dispatch();
  check(game.starts==1 && game.videoCutscene==null,'configured intro continues to countdown');
  game=state();game.chartingMode=true;
  check(!game.trySereinVideoIntro(),'chart playtest skips configured intros');
  game=state();Video.nextPlay=false;
  check(game.trySereinVideoIntro() && game.starts==0,'failed custom intro owns the pending countdown');
  FlxTimer.tick();check(game.starts==1,'failed custom intro starts countdown once');Video.nextPlay=true;
  File.saveContent(Paths.json('runtime-test/intro-video'),'{"version":1,"clip":"other","skippable":true,"storyOnly":false}');
  game=state();check(!game.trySereinVideoIntro() && game.videoCutscene==null,'missing custom intro allows normal start');
  game=state();game.endingSong=true;PlayState.isStoryMode=false;
  check(!game.trySereinVideoEnding(),'Story-only ending is skipped in Freeplay');
  game=state();game.endingSong=true;PlayState.isStoryMode=true;
  check(game.trySereinVideoEnding() && game.videoCutscene.loaded,'configured ending opens after the song');
  check(!game.trySereinVideoEnding(),'ending is attempted only once');
  game.videoCutscene.videoSprite.bitmap.onEndReached.dispatch();
  check(game.ends==1 && game.starts==0 && game.videoCutscene==null,'ending completion resumes Story progression');
  game=state();game.endingSong=true;check(game.trySereinVideoEnding(),'skippable ending starts');
  cutscene=game.videoCutscene;native=cutscene.videoSprite.bitmap;
  cutscene.holdingTime=1;Controls.instance.accept=true;cutscene.update(0);Controls.instance.accept=false;
  native.onEndReached.dispatch();
  check(game.ends==1 && game.starts==0 && game.videoCutscene==null,'ending skip and late decoder signal advance only once');
  game=state();var overlay=game.startVideo('intro.mp4',true,true,true);native=overlay.videoSprite.bitmap;
  game.endingSong=true;
  check(game.trySereinVideoEnding() && game.videoCutscene!=overlay && native.disposals==1,'configured ending replaces a looping in-song video');
  game.videoCutscene.videoSprite.bitmap.onEndReached.dispatch();
  check(game.ends==1 && game.starts==0,'ending still advances after replacing the overlay');
  game=state();game.endingSong=true;Video.nextPlay=false;
  check(game.trySereinVideoEnding() && game.ends==0,'ending decode failure schedules the continuation');
  FlxTimer.tick();check(game.ends==1 && game.starts==0,'failed ending advances once without restarting');Video.nextPlay=true;
  Sys.println('PASS: '+count+' actual script/video compatibility checks (display-free backend)');
 }
}
""",
}

if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="psych-runtime-tests-") as tmp:
        dest = Path(tmp)
        for name, text in FILES.items():
            path = dest / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)
        hscript = (ROOT / "source/psychlua/HScript.hx").read_text()
        custom = hscript[hscript.index("class CustomInterp "):hscript.index("\n#else\nclass HScript")]
        with (dest / "psychlua/HScript.hx").open("a") as f:
            f.write(custom)
        (dest/'backend/Startup.hx').write_text("package backend;class Startup {public static var messages:Array<String>=[];public static function mark(message:String):Void messages.push(message);}")
        (dest/'psychlua/DebugLuaText.hx').write_text("package psychlua;class DebugLuaText extends FlxSprite {public var text:String;public var color:Int;public var disableTime:Float;public function pushMessage(s:String,c:Int):Void{text=s;color=c;}}")
        (dest/'backend/MusicBeatState.hx').write_text('package backend;class MusicBeatState {static var vars:Map<String,Dynamic>=[];static var videos:Map<String,Dynamic>=[];public static function getVariables():Map<String,Dynamic> return vars;public static function getVideoHandlers():Map<String,Dynamic> return videos;}')
        (dest/'psychlua/ScriptedClass.hx').write_text('package psychlua;interface IScriptCustomBehaviour {public function hget(s:String):Dynamic;public function hset(s:String,v:Dynamic):Dynamic;}')
        (dest/'debug').mkdir()
        (dest/'debug/TraceDisplay.hx').write_text('package debug;class TraceDisplay {public static function addDebugText(s:String,c:Dynamic):Void {}}')
        play = (ROOT / "source/states/PlayState.hx").read_text()
        logging=play[play.index('\tpublic function addTextToDebug('):play.index('\n\t#end',play.index('\tpublic function addTextToDebug('))]
        logging=logging.replace('for (spr in luaDebugGroup.members)','for (spr in (cast luaDebugGroup.members:Array<psychlua.DebugLuaText>))')
        logging=logging.replace('addTextToDebug(', 'logBeforeDebugGroup(',1)
        video = play[play.index("\tpublic var videoCutscene:"):play.index("\n\tvar dialogueCount:")]
        (dest / "states").mkdir()
        (dest / "states/PlayState.hx").write_text("""package states;
class PlayState extends Scene {
 public static var instance:PlayState;public static var SONG:Dynamic={notes:[{}]};
 public static var seenCutscene:Bool=false;public static var startOnTime:Float=0;public static var isStoryMode:Bool=false;
 public var songName:String='runtime-test';public var chartingMode:Bool=false;public var skipCountdown:Bool=false;public var startingSong:Bool=false;
 public var luaDebugGroup:Dynamic=null;public var health:Float=1;public var errors:Array<String>=[];public var isDead:Bool=false;public var inCutscene:Bool=false;
 public var canPause:Bool=true;public var endingSong:Bool=false;public var generatedMusic:Bool=true;public var isCameraOnForcedPos:Bool=false;
 public var curStep:Int=0;public var playbackRate:Float=1;public var starts:Int=0;public var ends:Int=0;
 public function new(){super();instance=this;}
 public function startCountdown():Void starts++;public function endSong():Void ends++;
 public function moveCameraSection():Void{}public function addTextToDebug(message:String,color:Int):Void errors.push(message);
""" + video + logging + "\n}\n")
        diagnostics = Path("serein/scripting/ScriptDiagnostics.hx")
        (dest / diagnostics).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / "shared" / diagnostics, dest / diagnostics)
        for relative in ["backend/LegacyCompat.hx", "backend/video/LegacyVideoHandler.hx",
                         "backend/video/LegacyVideoSprite.hx", "hxcodec/flixel/FlxVideoSprite.hx",
                         "hxcodec/openfl/Video.hx", "psychlua/SScriptAdapter.hx", "objects/VideoSprite.hx"]:
            target = dest / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / "source" / relative, target)
        (dest / "intro.mp4").write_bytes(b"test fixture; decoder is a test double")
        (dest / 'runtime-test').mkdir()
        (dest / 'runtime-test/intro-video.json').write_text('{"version":1,"clip":"intro","skippable":false,"storyOnly":true}')
        (dest / 'runtime-test/ending-video.json').write_text('{"version":1,"clip":"intro","skippable":true,"storyOnly":true}')
        (dest / "invalid.sscript").write_text('function broken(')
        (dest / "native.sscript").write_text("""var ticks=0;
function onCreate() game.health += 0.25;
function onUpdate(elapsed:Float) return ++ticks * elapsed;
function getTicks() return ticks;
function broken() UnknownClass.call();
""")
        subprocess.run(["haxe", "-cp", str(dest), "-cp", str(ROOT / "shared"), "-cp", str(ROOT / "vendor/SScript-7.7.0/src"),
                        "-cp", str(ROOT / ".haxelib/lime/pinned/src"), "-lib", "hscript-iris",
                        "-D", "HSCRIPT_ALLOWED", "-D", "VIDEOS_ALLOWED", "-D", "hxvlc", "-D", "hscriptPos",
                        "--run", "RuntimeTests", str(dest)], cwd=ROOT, check=True)

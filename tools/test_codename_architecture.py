#!/usr/bin/env python3
"""Run actual Codename interpreter, packs, asset overlays and mod/state lifetimes.

Only the display, Flixel signals and compiled class bindings use doubles.
The mod fixtures are parsed and executed by the vendored codename-dev interpreter.
"""
from pathlib import Path
import shutil
import subprocess
import tempfile
from test_codename_scripts import FILES as GAMEPLAY_DOUBLES

ROOT=Path(__file__).resolve().parents[1]
FILES={k:v for k,v in GAMEPLAY_DOUBLES.items() if k not in {
 'ScriptTests.hx','fixture.hx','psychlua/HScript.hx','backend/codename/CodenameScripting.hx',
 'backend/codename/CodenameStage.hx','backend/codename/CodenameModAssets.hx'}}
FILES['psychlua/LuaUtils.hx']=FILES['psychlua/LuaUtils.hx'].replace('public static var Function_Stop:', 'public static var Function_Continue:String="continue";public static var Function_Stop:')
FILES.update({
'funkin/backend/system/framerate/Framerate.hx':'''package funkin.backend.system.framerate;
class Framerate {public static var enabled:Bool=false;}
''',
'import.hx':'''import flixel.FlxG;import backend.MusicBeatState;import backend.MusicBeatSubstate;
import states.PlayState;import sys.io.File;import sys.FileSystem;import FlxColor;
''',
'flixel/FlxBasic.hx':'''package flixel;class FlxBasic {public function new() {} }''',
'flixel/FlxG.hx':'''package flixel;
class Signal {
 var callbacks:Array<Dynamic>=[];public function new() {}
 public function add(fn:Dynamic):Void callbacks.push(fn);
 public function dispatch(?first:Dynamic,?second:Dynamic):Void {
  var args:Array<Dynamic>=first==null ? [] : second==null ? [first] : [first,second];
  for(fn in callbacks.copy()) Reflect.callMethod(null,fn,args);
 }
}
class TestSignals {
 public var preStateCreate=new Signal();public var postStateSwitch=new Signal();public var preStateSwitch=new Signal();
 public var preUpdate=new Signal();public var postUpdate=new Signal();public var focusGained=new Signal();
 public var focusLost=new Signal();public var gameResized=new Signal();public var preDraw=new Signal();public var postDraw=new Signal();
 public function new() {}
}
class FlxG {public static var signals=new TestSignals();public static var state:FlxState;public static var elapsed:Float=0.1;}
''',
'flixel/FlxState.hx':'''package flixel;
class FlxState extends FlxBasic {
 public var subState:FlxSubState;public var persistentUpdate:Bool=false;
 public var subStateOpened=new FlxG.Signal();public var subStateClosed=new FlxG.Signal();
 public function new() super();public function create():Void {}
 public function add(basic:FlxBasic):FlxBasic return basic;
 public function remove(basic:FlxBasic,splice:Bool=false):FlxBasic return basic;
 public function insert(index:Int,basic:FlxBasic):FlxBasic return basic;
 public function destroy():Void backend.codename.CodenameScripting.destroyState(this);
 public function openSubState(sub:FlxSubState):Void {subState=sub;sub.create();subStateOpened.dispatch(sub);}
 public function closeSubState():Void {var old=subState;subState=null;subStateClosed.dispatch(old);old.destroy();}
}
''',
'flixel/FlxSubState.hx':'''package flixel;class FlxSubState extends FlxState {public function new() super();}''',
'backend/MusicBeatState.hx':'''package backend;class MusicBeatState extends flixel.FlxState {public var scriptName:String;public function new() super();public static function switchState(state:flixel.FlxState):Void flixel.FlxG.state=state;}''',
'states/CodenameModsState.hx':'''package states;class CodenameModsState extends backend.MusicBeatState {public function new() super();}''',
'states/editors/MasterEditorMenu.hx':'''package states.editors;class MasterEditorMenu extends backend.MusicBeatState {public function new() super();}''',
'backend/MusicBeatSubstate.hx':'''package backend;
class MusicBeatSubstate extends flixel.FlxSubState {
 public function new() super();override public function create():Void backend.codename.CodenameScripting.bindState(this);
}
''',
'backend/codename/CodenameBindings.hx':'''package backend.codename;
class CodenameBindings {
 public static var errors:Array<String>=[];
 public static function currentState():Dynamic return FlxG.state;
 public static function currentGame():PlayState return PlayState.instance;
 public static function prepare(script:CodenameScript):Void {
  var defaults:Map<String,Dynamic>=["Std"=>Std,"Math"=>Math,"Reflect"=>Reflect,"StringTools"=>StringTools,"Type"=>Type,"Json"=>haxe.Json,
   "PlayState"=>PlayState,"ModState"=>CodenameModState,"ModSubState"=>CodenameModState.CodenameModSubState];
  for(k=>v in defaults) script.set(k,v);
 }
 public static function importAlias(path:String):Dynamic return path=="funkin.game.PlayState" ? PlayState : path.indexOf("funkin.backend.scripting.events.")==0 ? backend.codename.CodenameScript.CodenameEvent : null;
 public static function report(path:String,call:String,error:Dynamic):Void {errors.push(path+"/"+call+": "+Std.string(error));if(call=="load") Sys.println(errors[errors.length-1]);}
}
''',
'backend/codename/CodenameCompat.hx':'''package backend.codename;
class CodenameCompat {
 public static var active=true;public static var activeRoot:String;public static var difficulty="normal";
 public static var songFolder="test";public static var cameraTarget=0;public static var lastError="";
 public static var scriptLines:backend.codename.CodenameScript.CodenameLines;
 public static var chart:Dynamic={meta:{bpm:120},strumLines:[{type:0,characters:["dad"]},{type:1,characters:["bf"]},{type:2,characters:["gf"]}],noteTypes:[],events:[]};
 public static function lineInfo(id:Int):Dynamic return null;
 public static function allCharacters(game:PlayState):Array<objects.Character> return [game.gf,game.dad,game.boyfriend];
 public static function lineCharacters(game:PlayState,id:Int,role:Int):Array<objects.Character> return [role==1 ? game.boyfriend : role==0 ? game.dad : game.gf];
 public static function lineStrums(game:PlayState,id:Int,role:Int):Array<objects.StrumNote> return role==1 ? game.playerStrums.members : role==0 ? game.opponentStrums.members : [];
}
''',
'states/PlayState.hx':'''package states;
class Group {public var members:Array<objects.StrumNote>=[new objects.StrumNote()];public function new() {} }
@:keep class PlayState extends backend.MusicBeatState {
 public static var instance:PlayState;public static var storyDifficulty=0;public static var curStage="test-stage";
 public var gf=new objects.Character("duet");public var dad=new objects.Character("duet");public var boyfriend=new objects.Character("bf");
 public var playerStrums=new Group();public var opponentStrums=new Group();public var variables:Map<String,Dynamic>=[];
 public var defaultCamZoom:Float=0.9;public var health:Float=0.75;public var songSpeed:Float=1;
 public var songMisses=0;public var ratingPercent:Float=0.9;public var camZoomingMult:Float=1;public var isCameraOnForcedPos=false;
 public var curBeat=12;public var curStep=48;public function new() super();
}
''',
'ArchitectureTests.hx':r'''import backend.codename.CodenameScripting as S;
import backend.codename.CodenameScriptPack;
import backend.codename.CodenameModAssets as A;
import backend.codename.CodenameCompat as C;
import backend.codename.CodenameBindings as B;
import backend.codename.CodenameScript.CodenameEvent;
import backend.codename.CodenameModState;
import backend.codename.CodenameModState.CodenameModSubState;
using StringTools;
class ArchitectureTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function frame():Void {FlxG.signals.preUpdate.dispatch();FlxG.signals.postUpdate.dispatch();}
 static function main():Void {
  C.activeRoot=Sys.args()[0];A.mount(C.activeRoot);
  check(A.find("images/priority.txt").indexOf("[HIGH]")>=0,"high addon shadows mod");
  check(A.find("images/default.txt").indexOf("Plain")>=0,"plain addon shadows mod");
  check(A.find("images/low.txt")==C.activeRoot+"/images/low.txt","low addon sits below mod");
  check(A.find("images/low-only.txt").indexOf("[LOW]")>=0,"low addon fills missing asset");
  check(A.find("IMAGES/case.png").endsWith("[HIGH] Highest/images/Case.PNg"),"mixed-case asset keeps overlay priority and physical path on Android");
  check(A.script("data/helper.hx").endsWith(".hxc"),"extension fallback");
  check(A.script("songs/test/scripts/shadow").indexOf("Plain")>=0,"library priority before extension priority");
  check(A.scripts("songs/test/scripts").length==4,"overlaid script executes once per logical path");
  check(A.scripts("data/globals",true).length==1,"recursive globals skip LIB_ utilities");
  var blocked=false;try A.find("../secret") catch(e:Dynamic) blocked=true;check(blocked,"path traversal rejected");
  S.mount(C.activeRoot);
  check(S.staticVariables.get("visits")==0,"global initializes before a game exists");
  check(S.globals.scripts[0].nativeOwner==null,"global does not retain menu parent");
  check(S.staticVariables.get("recursiveLoaded")==true,"nested global loaded");
  check(S.staticVariables.get("modernGlobalLoaded")==true,"singular data/global directory is loaded");
  var state=new CodenameModState("Fixture",{value:7});FlxG.state=state;
  FlxG.signals.preStateCreate.dispatch(state);FlxG.signals.postStateSwitch.dispatch();
  check(S.staticVariables.get("stateCreated")==1 && S.staticVariables.get("statePostCreated")==1,"state create/postCreate exactly once");
  check(state.data.value==8,"state script inherits the actual parent fields");
  frame();check(S.staticVariables.get("stateUpdates")==1,"state update outside gameplay");
  var sub=new CodenameModSubState("Modal");state.openSubState(sub);
  check(S.staticVariables.get("subCreated")==1 && S.staticVariables.get("subPostCreated")==1,"substate lifecycle");
  var oldGlobal=S.staticVariables.get("globalUpdates");frame();
  check(S.staticVariables.get("stateUpdates")==1 && S.staticVariables.get("subUpdates")==1,"paused parent stops while substate runs");
  check(S.staticVariables.get("globalUpdates")==oldGlobal+1,"global runs during pause");
  state.closeSubState();check(S.staticVariables.get("subDestroyed")==1,"substate destroyed once");
  var e=new CodenameEvent();S.stateEvent(state,"onStateSwitch",e);check(e.cancelled,"state switch event can cancel");
  state.destroy();check(S.staticVariables.get("stateDestroyed")==1,"state destroyed once");
  var game=new PlayState();PlayState.instance=game;FlxG.state=game;S.beginGameplay(game);
  check(S.gameplay.scripts.length==4,"song, alternate extension and overlay loaded");
  check(S.gameplay.get("secondSawFirst")==10,"public variables shared by pack");
  check(S.gameplay.get("syntax")==11,"optional chaining and null coalescing assignment execute");
  check(S.gameplay.get("staticSeen")==2,"static mutation shared across global and gameplay");
  check(S.gameplay.get("mapSum")==9,"map key/value iteration");
  check(S.gameplay.get("literal")=="import funkin.game.PlayState;","import text in strings preserved");
  check(S.gameplay.get("aliasWorks")==true,"native imports support aliases");
  check(S.gameplay.get("classValue")==15,"script class and constructor execute");
  check(S.gameplay.get("sourceClassValue")==19,"script class import from source folder");
  check(S.gameplay.get("shadowValue")=="addon","shadowed base script never runs");
  check(game.gf.alpha==0.25 && game.dad.alpha==0.25,"same character script has independent live owners");
  check(S.characterPacks[0].publicVariables!=S.characterPacks[1].publicVariables,"character public scopes separate");
  check(S.stageScripts.publicVariables==S.gameplay.publicVariables && S.gameplay.get("stageOnly")==123,"stage joins native gameplay public scope");
  check(game.defaultCamZoom==1.1,"stage parent writes reach live camera baseline");
  S.dispatch("onCreatePost");S.dispatch("onCreatePost");
  check(S.gameplay.get("postCreates")==1,"postCreate not repeated");
  var imported=S.gameplay.importScript("data/helper");
  check(imported.get("helperSaw") == 10,"importScript inherits parent and public map before execution");
  check(imported.get("helperCreates")==1 && imported.get("helperPosts")==1,"late import receives lifecycle once");
  check(S.gameplay.importScript("data/helper")==imported,"duplicate import not reexecuted");
  var note=new objects.Note();S.dispatch("goodNoteHitPre",[note]);
  check(note.hitHealth==0.8 && note.noAnimation,"shared event mutation reaches following script and note");
  check(S.gameplay.get("secondHealth")==0.8,"following callback receives same event object");
  check(S.gameplay.get("allHitHealth")==0.8,"general hit uses same event");
  var dynamicPack=new CodenameScriptPack();
  var first=S.fromString("public var amount=2; function sum(v) amount+=v;","first.hx");
  var last=S.fromString("function sum(v) amount*=v;","last.hx");
  dynamicPack.add(last);dynamicPack.insert(0,first);dynamicPack.add(first);
  check(!first.loaded && dynamicPack.scripts.length==2,"pack attach is lazy and unique");
  dynamicPack.load();dynamicPack.callOne("sum",3);
  check(dynamicPack.get("amount")==15,"ordered callbacks share public variables");
  dynamicPack.remove(last);dynamicPack.callOne("sum",1);
  check(dynamicPack.get("amount")==16 && last.interp!=null,"remove keeps detached script alive");
  last.destroy();dynamicPack.destroy();
  var one=new CodenameScriptPack("event-test");one.importScript("data/event-first");one.importScript("data/event-second");
  var event=new CodenameEvent();one.event("probe",event);
  check(event.cancelled && !event.continueCalls && !event.data.second,"preventDefault stops subsequent scripts");
  var other=new CodenameScriptPack("isolation");other.importScript("data/isolation");
  check(other.get("publicAbsent")==true,"public values do not leak between packs");
  check(other.get("staticShared")==2,"static values accessible in a different pack");
  var failures=B.errors.length;S.gameplay.call("badCallback");S.gameplay.call("badCallback");
  check(B.errors.length==failures+1,"callback failure reported once");
  S.gameplay.call("afterFailure");check(S.gameplay.get("afterFailureValue")==10,"failed callback cannot poison the interpreter scope");
  S.invoke("namedFixtureCall",["hello"]);check(S.gameplay.get("namedCallValue")=="hello","HScript Call reaches public functions");
  var renamed=new CodenameEvent();renamed.event={name:"Before",params:[1]};renamed.name="After";renamed.params=[2];
  check(renamed.event.name=="After" && renamed.event.params[0]==2,"event aliases update native payload");
  var globals=S.globals;S.endGameplay();PlayState.instance=null;
  check(S.globals==globals && S.staticVariables.get("visits")==2,"globals and static values survive song end");
  check(globals.scripts[0].gameState==null && globals.scripts[0].get("strumLines")==null,"globals release destroyed game objects");
  one.destroy();one.destroy();other.destroy();
  S.unmount();check(S.staticVariables.keys().hasNext()==false && globals.scripts.length==0,"mod switch clears shared state and destroys scripts");
  check(B.errors.length==1,"supported mod fixture has no unexpected errors");
  Sys.println("PASS: "+count+" actual Codename architecture checks");
 }
}
''',
'mod/data/global.hxs':'''static var visits=0;static var globalUpdates=0;static var recursiveLoaded=false;
static var stateCreated=0;static var statePostCreated=0;static var stateUpdates=0;static var stateDestroyed=0;
static var subCreated=0;static var subPostCreated=0;static var subUpdates=0;static var subDestroyed=0;
function update(elapsed) globalUpdates++;
''',
'mod/data/globals/nested/init.hscript':'recursiveLoaded=true;',
 'mod/data/global/nested/modern.hx':'static var modernGlobalLoaded=true;',
'mod/data/globals/LIB_unused.hx':'throw "must not auto execute library";',
'mod/data/states/Fixture.hx':'''function create() {stateCreated++;data.value++;}
function postCreate() statePostCreated++;function update(elapsed) stateUpdates++;
function destroy() stateDestroyed++;function onStateSwitch(event) event.preventDefault();
''',
'mod/data/states/Modal.pack':'''function create() subCreated++;function postCreate() subPostCreated++;
function update(elapsed) subUpdates++;function destroy() subDestroyed++;
''',
'mod/songs/test/scripts/01-first.hscript':r'''import funkin.game.PlayState as NativePlayState;
// import MissingClass; must not be parsed inside a comment.
public var shared=10;var namedCallValue="";public function namedFixtureCall(value) namedCallValue=value;var literal="import funkin.game.PlayState;";var aliasWorks=NativePlayState==PlayState;
var object=null;var syntax=object?.x;syntax ??= 11;syntax ??= 99;
var typed:Map<String,Int>=["a"=>4,"b"=>5];var mapSum=0;for(k=>v in typed) mapSum+=v;
class Example {public var amount=0;function new(value) amount=value;function read() return amount;}
var classValue=new Example(15).read();
import my.Helper;var sourceClassValue=new Helper(19).read();
var postCreates=0;var afterFailureValue=0;
function create() visits++;
function postCreate() postCreates++;
function onPlayerHit(event) {event.healthGain=0.8;event.cancelAnim();}
function badCallback() {var shared=100;throw "fixture error";}
function afterFailure() afterFailureValue=shared;
''',
'mod/songs/test/scripts/02-second.hxc':'''var secondSawFirst=shared;var staticSeen=0;var secondHealth=0;var allHitHealth=0;
function create() {visits++;staticSeen=visits;}
function onPlayerHit(event) secondHealth=event.healthGain;
function onNoteHit(event) allHitHealth=event.healthGain;
''',
'mod/songs/test/scripts/03-extra.pack':'var packedFile=true;',
'mod/songs/test/scripts/shadow.hx':'var shadowValue="base";',
'mod/source/my/Helper.hscript':'class Helper {public var amount=0;function new(value) amount=value;function read() return amount;}',
'mod/data/helper.hxc':'''var helperSaw=shared;var helperCreates=0;var helperPosts=0;
function create() helperCreates++;function postCreate() helperPosts++;
''',
'mod/data/event-first.hx':'function probe(event) {event.data.second=false;event.preventDefault();}',
'mod/data/event-second.hx':'function probe(event) event.data.second=true;',
'mod/data/isolation.hx':'var publicAbsent=false;try { shared; } catch(error:Dynamic) { publicAbsent=true; }var staticShared=visits;',
'mod/data/stages/test-stage.hx':'public var stageOnly=123;function create() defaultZoom=1.1;',
'mod/data/characters/duet.hscript':'public var privateOwner=true;function create() alpha=0.25;',
'mod/addons/Plain/songs/test/scripts/shadow.hxc':'var shadowValue="addon";',
'mod/images/priority.txt':'mod',
'mod/images/default.txt':'mod',
'mod/images/low.txt':'mod',
'mod/images/case.png':'base',
'mod/addons/[HIGH] Highest/images/Case.PNg':'high',
'mod/addons/[HIGH] Highest/images/priority.txt':'high',
'mod/addons/Plain/images/default.txt':'normal',
'mod/addons/[LOW] Lowest/images/low.txt':'low',
'mod/addons/[LOW] Lowest/images/low-only.txt':'low',
})


# Rendering is verified separately by test_codename_shadow_hook.py.
FILES.update({
 'flixel/FlxSprite.hx': 'package flixel;class TestScale {public function new() {} public function set(x:Float,y:Float):Void {}}class FlxSprite {public var animation:Dynamic;public var scale=new TestScale();public function new() {} public function updateHitbox():Void {}public function makeGraphic(w:Int,h:Int,c:Int,unique:Bool=false,?key:String):FlxSprite return this;}',
 'flixel/util/FlxColor.hx': 'package flixel.util;enum abstract FlxColor(Int) from Int to Int {var WHITE=0xFFFFFFFF;}',
 'psychlua/ModchartSprite.hx': 'package psychlua;class ModchartSprite extends flixel.FlxSprite {}'
})

if __name__=='__main__':
 with tempfile.TemporaryDirectory(prefix='psych-codename-architecture-') as temporary:
  dest=Path(temporary)
  for name,text in FILES.items():
   path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
  for name in ['CodenameScript','CodenameSpriteTools','CodenameScriptSource','CodenameScriptPack','CodenameScripting','CodenameModAssets','CodenameModLayout','CodenameModState','CodenameStage','CodenameData']:
   shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',dest/'backend/codename'/f'{name}.hx')
  subprocess.run(['haxe','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'-D','HSCRIPT_ALLOWED','-D','hscriptPos',
   '--run','ArchitectureTests',str(dest/'mod')],cwd=dest,check=True)

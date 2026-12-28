#!/usr/bin/env python3
"""Exercise production editor rows, routes and workspaces with display doubles."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DESTINATIONS = ['ChartingState', 'ChartGeneratorState', 'CharacterEditorState', 'StageEditorState',
    'WeekEditorState', 'NoteSplashEditorState', 'DialogueEditorState', 'DialogueCharacterEditorState',
    'MenuCharacterEditorState', 'ChartConverterState', 'ModConverterState', 'CodenamePsychConverterState',
    'Scene3DPreviewState','CutsceneEditorState','SongEditorState','EngineLabState','ChartDoctorState']
FIXTURES = {
'import.hx': '''import backend.MusicBeatState;import backend.Paths;import backend.Mods;import backend.LoadingState;
import flixel.FlxG;import flixel.FlxSprite;import flixel.text.FlxText;import flixel.math.FlxPoint;import flixel.math.FlxMath;import flixel.util.FlxColor;''',
'backend/Controls.hx': '''package backend;class Controls {public var UI_UP_P=false;public var UI_DOWN_P=false;public var UI_LEFT_P=false;public var UI_RIGHT_P=false;public var BACK=false;public var ACCEPT=false;public function new() {}}''',
'flixel/FlxState.hx': '''package flixel;class FlxState {public var subState:Dynamic=null;public var openedMod:String;public var children:Array<Dynamic>=[];
public function new() {openedMod=backend.Mods.currentModDirectory;}public function create():Void {}public function update(elapsed:Float):Void {}public function destroy():Void {}public function add<T>(value:T):T {children.push(value);return value;}}''',
'backend/MusicBeatState.hx': '''package backend;class MusicBeatState extends flixel.FlxState {public var touchPad:Dynamic=null;public var controls=new Controls();public static var opened:flixel.FlxState=null;public static var switches=0;public static function switchState(value:flixel.FlxState):Void {opened=value;switches++;}}''',
'flixel/FlxG.hx': '''package flixel;import flixel.math.FlxPoint;class FlxG {public static var width=1280;public static var height=720;public static var touches:{list:Array<TestTouch>}={list:[]};
public static var camera:Dynamic={bgColor:0};public static var mouse=new TestMouse();public static var keys={justPressed:{TAB:false,PAGEUP:false,PAGEDOWN:false},pressed:{SHIFT:false}};
public static var sound:Dynamic={music:{volume:1.0},play:function(name:String,volume:Float=1):Void {}};}
class TestMouse {public var visible=false;public var justPressed=false;public var wheel=0;public var x:Float=0;public var y:Float=0;public function new() {}public function getScreenPosition(camera:Dynamic,result:FlxPoint):FlxPoint return result.set(x,y);}
class TestTouch {public var justReleased=false;public var touchPointID=4;public var justPressed=true;var x:Float;var y:Float;public function new(x:Float,y:Float) {this.x=x;this.y=y;}public function getScreenPosition(camera:Dynamic,p:FlxPoint):FlxPoint return p.set(x,y);}''',
'flixel/math/FlxPoint.hx': '''package flixel.math;class FlxPoint {public var x:Float;public var y:Float;public function new(x:Float=0,y:Float=0) {this.x=x;this.y=y;}public function set(x:Float=0,y:Float=0):FlxPoint {this.x=x;this.y=y;return this;}}''',
'flixel/math/FlxMath.hx': '''package flixel.math;class FlxMath {public static function wrap(value:Int,min:Int,max:Int):Int {var size=max-min+1;return min+((value-min)%size+size)%size;}}''',
'flixel/FlxSprite.hx': '''package flixel;class FlxSprite {public var x:Float;public var y:Float;public var width:Float=0;public var height:Float=0;public var exists=true;public var visible=true;public var color:Int=0;public var scrollFactor=new flixel.math.FlxPoint(1,1);
public function new(x:Float=0,y:Float=0) {this.x=x;this.y=y;}public var alpha=1.0;public function loadGraphic(key:String):FlxSprite return this;
public function screenCenter() {}public function updateHitbox() {}public function setGraphicSize(width:Int) {this.width=width;}
public function makeGraphic(width:Int,height:Int,color:Int):FlxSprite {this.width=width;this.height=height;this.color=color;return this;}}''',
'flixel/text/FlxText.hx': '''package flixel.text;class FlxText extends flixel.FlxSprite {public var text:String;public var size:Int;public var alignment:FlxTextAlign=LEFT;
public function new(x:Float=0,y:Float=0,width:Float=0,text:String='',size:Int=16) {super(x,y);this.width=width;this.text=text;this.size=size;this.height=size;}
public function setFormat(font:String,size:Int,color:Int,align:FlxTextAlign=LEFT):Void {this.size=size;this.color=color;}}
enum abstract FlxTextAlign(String) {var LEFT='left';var CENTER='center';}''',
'flixel/util/FlxColor.hx': '''package flixel.util;class FlxColor {public static inline var WHITE:Int=-1;}''',
'backend/Paths.hx': '''package backend;class Paths {public static function image(s:String):String return s;public static function sound(name:String):String return name;public static function font(name:String):String return name;}''',
'backend/Mods.hx': '''package backend;class Mods {public static var currentModDirectory='';public static function getModDirectories():Array<String> return ['mod-alpha','mod beta'];}''',
'backend/LoadingState.hx': '''package backend;class LoadingState {public static function loadAndSwitchState(state:flixel.FlxState,stopMusic:Bool=false):Void MusicBeatState.switchState(state);}''',
'backend/ui/SereinEditorTheme.hx': '''package backend.ui;class SereinEditorTheme {public static inline var BASE:Int=1;public static inline var PANEL:Int=2;public static inline var RAISED:Int=3;public static inline var ACCENT:Int=4;public static inline var TEXT:Int=5;public static inline var MUTED:Int=6;}''',
'backend/ui/SereinEditorChrome.hx': '''package backend.ui;class SereinEditorChrome extends flixel.FlxSprite {public function new(title:String,subtitle:String='') {super();}}''',
'objects/Character.hx': '''package objects;class Character {public static var DEFAULT_CHARACTER='bf';}''',
'states/FreeplayState.hx': '''package states;class FreeplayState {public static var cleanupCalls=0;public static function destroyFreeplayVocals():Void {cleanupCalls++;}}''',
'states/MainMenuState.hx': '''package states;class MainMenuState extends flixel.FlxState {}''',
}

FIXTURES.update({
'backend/CoolUtil.hx':'package backend;class CoolUtil {public static var folder="";public static function openFolder(path:String):Void folder=path;}',
'mobile/backend/MobileControls.hx':'package mobile.backend;class MobileControls {public static var busy=false;public static function ownsMenuTouch(p:Dynamic):Bool return busy;}',
'backend/WeekData.hx': '''package backend;class WeekData {public static function setDirectoryFromWeek():Void {Mods.currentModDirectory='';}}''',
'options/OptionsMenuTheme.hx': '''package options;class OptionsMenuTheme {
public static function syncAccent():Void {} public static function current():{accent:Int} return {accent:4};
public static function panelSurfaceColor():Int return 1;public static function panelHeaderColor():Int return 2;
public static function cardFill(selected:Bool):Int return selected?3:2;public static function bodyTextColor():Int return 5;
public static function footerTextColor():Int return 6;public static function readableTextOn(color:Int):Int return 5;
public static function cardStroke(selected:Bool):Int return selected?4:2;public static function cardTitleColor(selected:Bool):Int return selected?4:5;
}''',
'states/editors/EditorTheme.hx': '''package states.editors;class EditorTheme {
public static function label(x:Float,y:Float,width:Float,text:String,size:Int=16,?color:Int):flixel.text.FlxText {
var result=new flixel.text.FlxText(x,y,width,text,size);result.color=color==null?5:color;return result;}}
''',
})

TEST = r'''import states.editors.MasterEditorMenu;import backend.MusicBeatState;import backend.Mods;
import options.OptionsMenuTheme;import flixel.FlxG;import states.FreeplayState;
@:access(states.editors.MasterEditorMenu)
class EditorTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {checks++; if(!ok) throw message;}
 static function state(index:Int=0):MasterEditorMenu {
  FlxG.touches.list=[]; FlxG.mouse.justPressed=false; FlxG.mouse.wheel=0;
  MusicBeatState.opened=null; MusicBeatState.switches=0;
  Mods.currentModDirectory='mod beta';
  MasterEditorMenu.lastSelected=index;
  var s=new MasterEditorMenu();s.create();s.update(0.2);
  return s;
 }
 static function tap(s:MasterEditorMenu,x:Float,y:Float,dy:Float=0):Void {
  #if mobile
  FlxG.touches.list=[new flixel.FlxG.TestTouch(x,y)];
  s.update(0.016);check(MusicBeatState.opened==null,'wait for touch release');
  var end=new flixel.FlxG.TestTouch(x,y+dy);
  end.justPressed=false;end.justReleased=true;FlxG.touches.list=[end];
  s.update(0.016);FlxG.touches.list=[];
  #else
  FlxG.mouse.x=x;FlxG.mouse.y=y;FlxG.mouse.justPressed=true;
  s.update(0.016);FlxG.mouse.justPressed=false;
  #end
 }
 static function main() {
  var routes=['chart'=>'ChartingState','chart-doctor'=>'ChartDoctorState','engine-lab'=>'EngineLabState','camera'=>'ChartingState',
   'animation'=>'CharacterEditorState','stage'=>'StageEditorState','event'=>'ChartingState',
   'stage-preview'=>'ChartingState','song'=>'SongEditorState','generator'=>'ChartGeneratorState',
   'week'=>'WeekEditorState','splash'=>'NoteSplashEditorState','menu-character'=>'MenuCharacterEditorState',
   'dialogue'=>'DialogueEditorState','portrait'=>'DialogueCharacterEditorState','cutscene'=>'CutsceneEditorState',
   'chart-converter'=>'ChartConverterState','mod-converter'=>'ModConverterState','codename'=>'CodenamePsychConverterState'];
  #if SEREIN_3D routes.set('3d','Scene3DPreviewState'); #end
  var s=state();
  var ids=[for(t in s.tools)t.id];
  for (id in routes.keys()) {
   var i=ids.indexOf(id);
   check(i>=0,'missing '+id);
   for (pointer in [false,true]) {
    s=state(i);
    check(s.heading.text==s.tools[i].title && s.names[i-s.first].text==s.heading.text,'row '+id);
    if(pointer) tap(s,910,115+53*(i-s.first));
    else {s.controls.ACCEPT=true;s.update(0.016);}
    s.update(0.016);
    check(MusicBeatState.switches==1,'one transition '+id);
    var actual=MusicBeatState.opened;
    check(Type.getClassName(Type.getClass(actual))=='states.editors.'+routes.get(id),'destination '+id);
    check(actual.openedMod=='mod beta','workspace '+id);
    if(['camera','event','stage-preview'].contains(id)) check(Reflect.field(actual,'mode')==id,'charting mode '+id);
   }
  }
  #if desktop
  s=state(ids.indexOf('logs'));s.controls.ACCEPT=true;s.update(0.016);
  check(backend.CoolUtil.folder=='logs' && MusicBeatState.opened==null,'log shortcut');
  #else
  check(!ids.contains('logs'),'no desktop shortcut');
  #end
  s=state();tap(s,1225,667);check(Mods.currentModDirectory=='','wrap folders');
  tap(s,859,667);check(Mods.currentModDirectory=='mod beta','previous mod');
  tap(s,550,111);check(MusicBeatState.opened==null,'outside');
  s.controls.UI_UP_P=true;s.update(0.016);s.controls.UI_UP_P=false;
  check(s.selected==ids.length-1,'wrap up');
  #if mobile
  s=state();tap(s,930,390,-95);check(s.selected==2 && !s.opening,'swipe');
  mobile.backend.MobileControls.busy=true;tap(s,930,120);check(!s.opening,'owned touch');mobile.backend.MobileControls.busy=false;
  #end
  s=state();tap(s,1190,41);check(Std.isOfType(MusicBeatState.opened,states.MainMenuState),'back');
  s.destroy();check(!FlxG.mouse.visible,'cursor');
  Sys.println('PASS '+checks+' editor menu routing checks '+#if mobile 'mobile' #else 'desktop' #end);
 }
}'''

def main():
    with tempfile.TemporaryDirectory(prefix='serein-editor-launcher-') as temporary:
        dest=Path(temporary);fixtures=dict(FIXTURES)
        for name in DESTINATIONS:
            constructor='public function new(id:String,player:Bool) {super();}' if name=='CharacterEditorState' else 'public var mode:String;public function new(open:Bool=false,?mode:String) {super();this.mode=mode;}' if name=='ChartingState' else ''
            fixtures['states/editors/'+name+'.hx']='package states.editors;class '+name+' extends flixel.FlxState {'+constructor+'}'
        for relative,body in fixtures.items():
            path=dest/relative;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(body)
        shutil.copy2(ROOT/'source/states/editors/MasterEditorMenu.hx',dest/'states/editors/MasterEditorMenu.hx')
        (dest/'EditorTests.hx').write_text(TEST)
        for platform in ('desktop','mobile'):
            for scene in (False,True):
                command=[os.environ.get('HAXE','haxe'),'-cp',str(dest),'-D','MODS_ALLOWED','-D',platform]
                if scene:command+=['-D','SEREIN_3D']
                subprocess.run(command+['--run','EditorTests'],cwd=ROOT,check=True)

if __name__=='__main__':main()

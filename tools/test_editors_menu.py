#!/usr/bin/env python3
"""Exercise production editor cards, routes and workspaces with display doubles."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DESTINATIONS = ['ChartingState', 'ChartGeneratorState', 'CharacterEditorState', 'StageEditorState',
    'WeekEditorState', 'NoteSplashEditorState', 'DialogueEditorState', 'DialogueCharacterEditorState',
    'MenuCharacterEditorState', 'ChartConverterState', 'ModConverterState', 'CodenamePsychConverterState',
    'Scene3DPreviewState']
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
class TestTouch {public var justPressed=true;var x:Float;var y:Float;public function new(x:Float,y:Float) {this.x=x;this.y=y;}public function getScreenPosition(camera:Dynamic,p:FlxPoint):FlxPoint return p.set(x,y);}''',
'flixel/math/FlxPoint.hx': '''package flixel.math;class FlxPoint {public var x:Float;public var y:Float;public function new(x:Float=0,y:Float=0) {this.x=x;this.y=y;}public function set(x:Float=0,y:Float=0):FlxPoint {this.x=x;this.y=y;return this;}}''',
'flixel/math/FlxMath.hx': '''package flixel.math;class FlxMath {public static function wrap(value:Int,min:Int,max:Int):Int {var size=max-min+1;return min+((value-min)%size+size)%size;}}''',
'flixel/FlxSprite.hx': '''package flixel;class FlxSprite {public var x:Float;public var y:Float;public var width:Float=0;public var height:Float=0;public var exists=true;public var visible=true;public var color:Int=0;public var scrollFactor=new flixel.math.FlxPoint(1,1);
public function new(x:Float=0,y:Float=0) {this.x=x;this.y=y;}public function makeGraphic(width:Int,height:Int,color:Int):FlxSprite {this.width=width;this.height=height;this.color=color;return this;}}''',
'flixel/text/FlxText.hx': '''package flixel.text;class FlxText extends flixel.FlxSprite {public var text:String;public var size:Int;public var alignment:FlxTextAlign=LEFT;
public function new(x:Float=0,y:Float=0,width:Float=0,text:String='',size:Int=16) {super(x,y);this.width=width;this.text=text;this.size=size;this.height=size;}
public function setFormat(font:String,size:Int,color:Int,align:FlxTextAlign=LEFT):Void {this.size=size;this.color=color;}}
enum abstract FlxTextAlign(String) {var LEFT='left';var CENTER='center';}''',
'flixel/util/FlxColor.hx': '''package flixel.util;class FlxColor {public static inline var WHITE:Int=-1;}''',
'backend/Paths.hx': '''package backend;class Paths {public static function sound(name:String):String return name;public static function font(name:String):String return name;}''',
'backend/Mods.hx': '''package backend;class Mods {public static var currentModDirectory='';public static function getModDirectories():Array<String> return ['mod-alpha','mod beta'];}''',
'backend/LoadingState.hx': '''package backend;class LoadingState {public static function loadAndSwitchState(state:flixel.FlxState,stopMusic:Bool=false):Void MusicBeatState.switchState(state);}''',
'backend/ui/SereinEditorTheme.hx': '''package backend.ui;class SereinEditorTheme {public static inline var BASE:Int=1;public static inline var PANEL:Int=2;public static inline var RAISED:Int=3;public static inline var ACCENT:Int=4;public static inline var TEXT:Int=5;public static inline var MUTED:Int=6;}''',
'backend/ui/SereinEditorChrome.hx': '''package backend.ui;class SereinEditorChrome extends flixel.FlxSprite {public function new(title:String,subtitle:String='') {super();}}''',
'objects/Character.hx': '''package objects;class Character {public static var DEFAULT_CHARACTER='bf';}''',
'states/FreeplayState.hx': '''package states;class FreeplayState {public static var cleanupCalls=0;public static function destroyFreeplayVocals():Void {cleanupCalls++;}}''',
'states/MainMenuState.hx': '''package states;class MainMenuState extends flixel.FlxState {}''',
}

FIXTURES.update({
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
 static function check(ok:Bool,message:String):Void {checks++;if(!ok)throw message;}
 static function opened():String return MusicBeatState.opened==null ? null : Type.getClassName(Type.getClass(MusicBeatState.opened));
 static function state(category:Int=0,index:Int=0,mod:String=''):MasterEditorMenu {
  MusicBeatState.opened=null;MusicBeatState.switches=0;FreeplayState.cleanupCalls=0;FlxG.sound.music.volume=1;
  FlxG.mouse.justPressed=false;FlxG.mouse.visible=true;FlxG.mouse.wheel=0;
  FlxG.keys.justPressed.TAB=FlxG.keys.justPressed.PAGEUP=FlxG.keys.justPressed.PAGEDOWN=false;
  FlxG.keys.pressed.SHIFT=false;FlxG.touches.list=[];Mods.currentModDirectory=mod;
  MasterEditorMenu.lastCategory=category;MasterEditorMenu.lastSelected=index;
  var s=new MasterEditorMenu();s.create();s.inputDelay=0;return s;
 }
 static function pointer(x:Float,y:Float):Void {
  #if mobile FlxG.touches.list=[new flixel.FlxG.TestTouch(x,y)];
  #else FlxG.mouse.x=x;FlxG.mouse.y=y;FlxG.mouse.justPressed=true; #end
 }
 static function clearPointer():Void {FlxG.touches.list=[];FlxG.mouse.justPressed=false;}
 static function cardPointer(s:MasterEditorMenu,index:Int):Void {var card=s.cardBorders[index];pointer(card.x+card.width/2,card.y+card.height/2);}
 static function main():Void {
  var groups=[['ChartingState','ChartGeneratorState','CharacterEditorState','StageEditorState','WeekEditorState','NoteSplashEditorState'],
   ['MenuCharacterEditorState','DialogueEditorState','DialogueCharacterEditorState' #if SEREIN_3D ,'Scene3DPreviewState' #end],
   ['ChartConverterState','ModConverterState','CodenamePsychConverterState']];
  var s=state();
  check(s.categories.length==3,'three authoring groups are available');
  check(s.directMenuTouch && s.touchPad==null,'direct touch has no competing virtual pad');
  check(s.visibleTools[0].title=='Chart Editor' && s.visibleTools[1].title=='Chart Generator','generator is beside the chart editor');
  check(s.cardBorders[0].y==s.cardBorders[1].y && s.cardBorders[1].x>s.cardBorders[0].x+s.cardBorders[0].width,'first row has separate adjacent cards');
  for(category in 0...groups.length) {
   var classes=groups[category];s=state(category);
   check(s.visibleTools.length==classes.length,'group shows all of its tools');
   for(i in classes.length...s.cardBorders.length) check(!s.cardBorders[i].visible && !s.cardTitles[i].visible,'unused card and text are hidden');
   for(i in 0...classes.length) {
    s=state(category,i,'mod-alpha');var card=s.cardBorders[i];
    check(card.x>=28 && card.y>=162 && card.x+card.width<=FlxG.width-28 && card.y+card.height<552,'viewport contains every visible card');
    s.controls.ACCEPT=true;s.update(0.016);check(opened()=='states.editors.'+classes[i],'Enter opens '+classes[i]);
    check(Mods.currentModDirectory=='mod-alpha' && MusicBeatState.opened.openedMod=='mod-alpha','Enter retains selected mod');
    check(!FlxG.mouse.visible && FlxG.sound.music.volume==0 && FreeplayState.cleanupCalls==1,'transition releases cursor/audio');
    s.update(0.016);check(MusicBeatState.switches==1 && FreeplayState.cleanupCalls==1,'held Enter transitions once');
    s=state(category,0,'mod beta');cardPointer(s,i);s.update(0.016);check(opened()=='states.editors.'+classes[i],'pointer opens '+classes[i]);
    check(MusicBeatState.opened.openedMod=='mod beta','pointer retains mod name containing space');
   }
  }
  s=state();s.controls.UI_DOWN_P=true;s.update(0.016);s.controls.UI_DOWN_P=false;check(s.selected==2,'Down moves one row');
  s.controls.UI_RIGHT_P=true;s.update(0.016);s.controls.UI_RIGHT_P=false;check(s.selected==3,'Right moves one card');
  check(s.cardBorders[3].color==OptionsMenuTheme.cardStroke(true) && s.cardTitles[3].color==OptionsMenuTheme.cardTitleColor(true),'selection refreshes highlight');
  s.controls.UI_UP_P=true;s.update(0.016);s.controls.UI_UP_P=false;check(s.selected==1,'Up preserves column');
  s.controls.UI_LEFT_P=true;s.update(0.016);s.controls.UI_LEFT_P=false;check(s.selected==0,'Left returns to first card');
  s.controls.UI_LEFT_P=true;s.update(0.016);s.controls.UI_LEFT_P=false;check(s.selected==5,'left edge wraps inside the group');
  s.controls.UI_RIGHT_P=true;s.update(0.016);s.controls.UI_RIGHT_P=false;check(s.selected==0,'right edge wraps');
  FlxG.keys.justPressed.TAB=true;s.update(0.016);FlxG.keys.justPressed.TAB=false;check(s.category==1 && s.selected==0,'Tab selects next group');
  FlxG.keys.pressed.SHIFT=true;FlxG.keys.justPressed.TAB=true;s.update(0.016);FlxG.keys.justPressed.TAB=false;FlxG.keys.pressed.SHIFT=false;
  check(s.category==0,'Shift Tab selects previous group');
  pointer(500,138);s.update(0.016);clearPointer();check(s.category==2 && opened()==null,'touchable group buttons select without launching');
  var restored=new MasterEditorMenu();restored.create();check(restored.category==s.category && restored.selected==s.selected,'return remembers selected group and tool');

  s=state(0,0,'mod beta');check(s.curDirectory==2 && Mods.currentModDirectory=='mod beta','create preserves selected mod');
  check(s.directoryText.text.indexOf('mod beta')>=0,'label names selected mod');
  FlxG.keys.justPressed.PAGEDOWN=true;s.update(0.016);FlxG.keys.justPressed.PAGEDOWN=false;check(Mods.currentModDirectory=='' && s.curDirectory==0,'next mod wraps to built-in');
  FlxG.keys.justPressed.PAGEUP=true;s.update(0.016);FlxG.keys.justPressed.PAGEUP=false;check(Mods.currentModDirectory=='mod beta','previous mod wraps to last mod');
  s=state();pointer(FlxG.width-70,580);s.update(0.016);clearPointer();check(Mods.currentModDirectory=='mod-alpha' && opened()==null,'right workspace arrow changes mod only');
  pointer(60,580);s.update(0.016);clearPointer();check(Mods.currentModDirectory=='' && opened()==null,'left workspace arrow returns to built-in');
  pointer(500,580);s.update(0.016);clearPointer();check(Mods.currentModDirectory=='' && opened()==null,'workspace label does not launch');

  s=state(0,0,'mod-alpha');s.controls.BACK=true;s.controls.ACCEPT=true;cardPointer(s,1);s.update(0.016);
  check(opened()=='states.MainMenuState' && MusicBeatState.switches==1,'Back takes priority over Enter and pointer');
  s=state();pointer(FlxG.width-80,45);s.controls.ACCEPT=true;s.update(0.016);check(opened()=='states.MainMenuState' && MusicBeatState.switches==1,'header Back tap does not also launch');
  s=state(0,0,'mod-alpha');s.subState={};s.controls.ACCEPT=true;s.controls.BACK=true;FlxG.keys.justPressed.PAGEDOWN=true;cardPointer(s,1);s.update(0.016);
  check(opened()==null && Mods.currentModDirectory=='mod-alpha' && s.selected==0,'modal blocks all input and workspace changes');
  s.subState=null;s.controls.BACK=false;FlxG.keys.justPressed.PAGEDOWN=false;clearPointer();s.update(0.016);check(opened()=='states.editors.ChartingState','input resumes after modal');
  s=state();s.inputDelay=0.15;s.controls.ACCEPT=true;s.update(0.016);check(opened()==null,'entry delay prevents held input opening a tool');

  s=state();pointer(100,700);s.update(0.016);clearPointer();check(opened()==null,'footer tap is ignored');
  s=state(2);pointer(60,450);s.update(0.016);clearPointer();check(opened()==null,'unused card position cannot launch a tool');
  s=state();var card=s.cardBorders[0];pointer(card.x+card.width,card.y+20);s.update(0.016);clearPointer();check(opened()==null,'right card boundary is exclusive');
  pointer(card.x+20,card.y+card.height);s.update(0.016);clearPointer();check(opened()==null,'bottom card boundary is exclusive');
  s.cardBorders[0].visible=false;cardPointer(s,0);s.update(0.016);clearPointer();check(opened()==null,'hidden card is ignored');
  s.cardBorders[0].visible=true;s.cardBorders[0].exists=false;cardPointer(s,0);s.update(0.016);clearPointer();check(opened()==null,'missing card is ignored');
  s=state();cardPointer(s,1);s.controls.ACCEPT=true;
  #if mobile var another=s.cardBorders[2];FlxG.touches.list.push(new flixel.FlxG.TestTouch(another.x+10,another.y+10)); #end
  s.update(0.016);s.update(0.016);check(opened()=='states.editors.ChartGeneratorState' && MusicBeatState.switches==1,'pointer, Enter and repeated input produce one transition');
  s=state();s.destroy();check(!FlxG.mouse.visible,'destroy releases cursor');
  Sys.println('PASS: '+checks+' production editor routing/input/workspace checks; '+#if mobile 'mobile' #else 'desktop' #end+'; display/transition doubles');
 }
}'''

def main():
    with tempfile.TemporaryDirectory(prefix='serein-editor-launcher-') as temporary:
        dest=Path(temporary);fixtures=dict(FIXTURES)
        for name in DESTINATIONS:
            constructor='public function new(id:String,player:Bool) {super();}' if name=='CharacterEditorState' else ''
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

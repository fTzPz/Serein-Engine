#!/usr/bin/env python3
"""Run production MainMenuState input and routing with display/transition doubles."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
FIXTURES={
'import.hx': '''import backend.MusicBeatState;import backend.Paths;import backend.Mods;import backend.ClientPrefs;import backend.Achievements;
import flixel.FlxG;import flixel.FlxSprite;import flixel.group.FlxGroup.FlxTypedGroup;import flixel.text.FlxText;
import flixel.math.FlxPoint;import flixel.math.FlxMath;import flixel.util.FlxColor;import flixel.util.FlxTimer;
import flixel.tweens.FlxTween;import flixel.tweens.FlxEase;''',
'mobile/backend/MobileControls.hx': '''package mobile.backend;class MobileControls {public static function ownsMenuTouch(t:flixel.FlxG.TestTouch):Bool return t.owned;}''',
'backend/Controls.hx': '''package backend;class Controls {public var UI_UP_P=false;public var UI_DOWN_P=false;public var UI_LEFT_P=false;public var UI_RIGHT_P=false;
public var BACK=false;public var ACCEPT=false;public function new() {} public function justPressed(name:String):Bool return false;}''',
'flixel/FlxState.hx': '''package flixel;class FlxState {public var subState:Dynamic=null;public var persistentUpdate=false;public var persistentDraw=false;
public function new() {} public function create():Void {} public function update(elapsed:Float):Void {} public function destroy():Void {} public function beatHit():Void {}
public function add<T>(value:T):T return value;public function openSubState(value:Dynamic):Void subState=value;}''',
'backend/MusicBeatState.hx': '''package backend;class MusicBeatState extends flixel.FlxState {public var touchPad:Dynamic=null;public var controls=new Controls();
public static var opened:flixel.FlxState=null;public static var switches=0;public static function switchState(value:flixel.FlxState):Void {opened=value;switches++;}}''',
'flixel/FlxG.hx': '''package flixel;import flixel.math.FlxPoint;class FlxG {public static var width=1280;public static var height=720;
public static var touches:{list:Array<TestTouch>}={list:[]};public static var camera:Dynamic={};public static var mouse=new TestMouse();public static var sound:Dynamic={music:null,play:function(name:String):Void {}};}
class TestMouse {public var visible=false;public var justMoved=false;public var justPressed=false;public var justPressedRight=false;
public var x:Float=0;public var y:Float=0;public var camera:Dynamic=null;public function new() {}
public function getScreenPosition(camera:Dynamic,result:FlxPoint):FlxPoint {this.camera=camera;return result.set(x,y);}}
class TestTouch {public var justPressed=true;public var owned:Bool;var x:Float;var y:Float;public function new(x:Float,y:Float,owned:Bool) {this.x=x;this.y=y;this.owned=owned;}public function getScreenPosition(camera:Dynamic,p:FlxPoint):FlxPoint return p.set(x,y);}''',
'flixel/math/FlxPoint.hx': '''package flixel.math;class FlxPoint {public var x:Float;public var y:Float;public function new(x:Float=0,y:Float=0) {this.x=x;this.y=y;}
public function set(x:Float=0,y:Float=0):FlxPoint {this.x=x;this.y=y;return this;}}''',
'flixel/math/FlxMath.hx': '''package flixel.math;class FlxMath {public static function wrap(value:Int,min:Int,max:Int):Int return min+(value-min+max-min+1)%(max-min+1);}''',
'flixel/FlxSprite.hx': '''package flixel;extern class FlxSprite {public var x:Float;public var y:Float;public var width:Float;public var height:Float;
public var frameWidth:Int;public var frameHeight:Int;public var scale:flixel.math.FlxPoint;public var scrollFactor:flixel.math.FlxPoint;
public var frames:Dynamic;public var animation:Dynamic;public var color:Int;public var visible:Bool;public var alpha:Float;public var antialiasing:Bool;public var blend:Dynamic;
public function new(x:Float=0,y:Float=0);public function loadGraphic(data:Dynamic,animated:Bool=false,w:Int=0,h:Int=0):FlxSprite;
public function makeGraphic(w:Int,h:Int,color:Int):FlxSprite;public function setGraphicSize(w:Int,h:Int=0):Void;public function updateHitbox():Void;}''',
'flixel/group/FlxGroup.hx': '''package flixel.group;extern class FlxTypedGroup<T> {public function new();public function add(value:T):T;}''',
'flixel/text/FlxText.hx': '''package flixel.text;extern class FlxText extends flixel.FlxSprite {public var borderSize:Float;
public function new(x:Float=0,y:Float=0,w:Float=0,text:String="",size:Int=16);
public function setFormat(font:String,size:Int,color:Int,align:Dynamic,border:FlxTextBorderStyle,borderColor:Int):Void;}
enum abstract FlxTextBorderStyle(Int) {var OUTLINE=1;}''',
'flixel/util/FlxColor.hx': '''package flixel.util;class FlxColor {public static inline var WHITE:Int=-1;public static inline var BLACK:Int=0xFF000000;}''',
'flixel/util/FlxTimer.hx': '''package flixel.util;class FlxTimer {public function new() {} public function start(time:Float,callback:FlxTimer->Void):FlxTimer {callback(this);return this;}}''',
'flixel/tweens/FlxTween.hx': '''package flixel.tweens;class FlxTween {public static function cancelTweensOf(value:Dynamic):Void {} public static function tween(value:Dynamic,fields:Dynamic,time:Float,options:Dynamic):Void {}}''',
'flixel/tweens/FlxEase.hx': '''package flixel.tweens;class FlxEase {public static function quadOut(value:Float):Float return value;}''',
'flixel/effects/FlxFlicker.hx': '''package flixel.effects;class FlxFlicker {public static function flicker(value:Dynamic,time:Float,interval:Float,endVisible:Bool,force:Bool=true,callback:Dynamic=null):Void {if(callback!=null) callback(null);}}''',
'openfl/display/BitmapData.hx': '''package openfl.display;extern class BitmapData {public var width:Int;public var height:Int;public function new(w:Int,h:Int,transparent:Bool=true,color:Int=0);public function fillRect(rectangle:Dynamic,color:Int):Void;public function draw(value:Dynamic):Void;}''',
'openfl/display/Shape.hx': '''package openfl.display;extern class Shape {public var graphics:Dynamic;public function new();}''',
'openfl/display/BlendMode.hx': '''package openfl.display;class BlendMode {public static var MULTIPLY="multiply";}''',
'openfl/geom/Rectangle.hx': '''package openfl.geom;extern class Rectangle {public function new(x:Float,y:Float,w:Float,h:Float);}''',
'backend/Paths.hx': '''package backend;class Paths {public static function sound(name:String):String return name;public static function font(name:String):String return name;
public static function image(name:String):Dynamic return null;public static function getSparrowAtlas(name:String):Dynamic return null;}''',
'backend/ClientPrefs.hx': '''package backend;class ClientPrefs {public static var data:Dynamic={flashing:false,antialiasing:true};}''',
'backend/ui/MenuTouchStyle.hx':'''package backend.ui;class MenuTouchStyle {public static function addMainMenu(state:Dynamic):Void {} public static function shortcut(pad:Dynamic):String return null;public static function ownsPoint(pad:Dynamic,x:Float,y:Float):Bool return false;}''',
'backend/EngineInfo.hx': '''package backend;class EngineInfo { public static var NAME="J-slice Engine"; public static var DISPLAY_VERSION="v1";public static inline var VERSION="1.0.6";}''',
'backend/Mods.hx': '''package backend;class Mods {public static function pushGlobalMods():Void {} public static function loadTopMod():Void {}}''',
'backend/Achievements.hx': '''package backend;class Achievements {public static function unlock(name:String):Void {} public static function reloadList():Void {}}''',
'backend/codename/CodenameCompat.hx': '''package backend.codename;class CodenameCompat {public static function deactivate():Void {}}''',
'backend/ui/JSliceMenuArt.hx': '''package backend.ui;class JSliceMenuArt {public static function panelSheet(w:Int,h:Int,white:Bool=false):openfl.display.BitmapData return null;}''',
'backend/ui/MainMenuArt.hx': '''package backend.ui;class MainMenuArt {public static function storySheet():openfl.display.BitmapData return null;}''',
'states/PlayState.hx': '''package states;class PlayState {public static var SONG:Dynamic=null;public static var stageUI="normal";}''',
'options/OptionsState.hx': '''package options;class OptionsState extends flixel.FlxState {public static var onPlayState=false;}''',
'states/editors/MasterEditorMenu.hx': '''package states.editors;class MasterEditorMenu extends flixel.FlxState {}''',
}
for name in ['StoryMenuState','FreeplayState','CreditsState','ModsMenuState','CodenameModsState','AchievementsMenuState','TitleState']:
    FIXTURES['states/'+name+'.hx']='package states;class '+name+' extends flixel.FlxState {}'

TEST=r'''import states.MainMenuState;import backend.MusicBeatState;import backend.ui.MainMenuModel;import flixel.FlxG;
@:access(states.MainMenuState)
class MouseTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function pointer(x:Float,y:Float,moved:Bool=false,clicked:Bool=false):Void {
  FlxG.mouse.x=x;FlxG.mouse.y=y;FlxG.mouse.justMoved=moved;FlxG.mouse.justPressed=clicked;
 }
 static function state():MainMenuState {
  MusicBeatState.opened=null;MusicBeatState.switches=0;FlxG.mouse.visible=false;
  FlxG.mouse.justPressedRight=false;pointer(960,350);
  #if mobile FlxG.touches.list=[]; #end
  var s=new MainMenuState();s.model=new MainMenuModel(true,true);s.optionShit=s.model.main;
  return s;
 }
 static function main():Void {
  var destinations=["story_mode"=>"states.StoryMenuState","freeplay"=>"states.FreeplayState","mods"=>"states.ModsMenuState",
   "editors"=>"states.editors.MasterEditorMenu","credits"=>"states.CreditsState","options"=>"options.OptionsState","codename_mods"=>"states.CodenameModsState"];
  for(name=>destination in destinations) {
   var s=state();var box=MainMenuModel.bounds(name);pointer(box.x+box.width/2,box.y+box.height/2);s.update(0.016);
   check(s.model.selected==name,"stationary hover selects "+name);
   check(FlxG.mouse.visible && FlxG.mouse.camera==FlxG.camera,"visible cursor uses game-screen coordinates");
   s.update(10);check(FlxG.mouse.visible,"cursor stays visible after idle timeout");
   FlxG.mouse.justPressedRight=true;s.update(0.016);check(MusicBeatState.opened==null,"right click cannot open a section");
   FlxG.mouse.justPressedRight=false;FlxG.mouse.justPressed=true;s.update(0.016);
   check(Type.getClassName(Type.getClass(MusicBeatState.opened))==destination,"left click opens "+name);
   check(!FlxG.mouse.visible,"cursor is released during state transition");s.update(0.016);
   check(MusicBeatState.switches==1,"transition prevents duplicate activation");
  }
  var s=state();pointer(300,300,true);s.update(0.016);check(s.model.selected=="freeplay","mouse selects Freeplay");
  pointer(300,300);s.controls.UI_DOWN_P=true;s.update(0.016);s.controls.UI_DOWN_P=false;s.update(0.016);
  check(s.model.selected=="mods" && FlxG.mouse.visible,"stationary pointer cannot undo keyboard selection");
  pointer(301,300,true);s.update(0.016);check(s.model.selected=="freeplay","movement resumes mouse navigation");
  pointer(1100,560);s.controls.UI_DOWN_P=true;s.update(0.016);s.controls.UI_DOWN_P=false;
  check(s.model.selected=="mods","pointer position alone does not steal keyboard selection");
  FlxG.mouse.justPressed=true;s.update(0.016);
  check(Type.getClassName(Type.getClass(MusicBeatState.opened))=="options.OptionsState","click selects the pointed section after keyboard input");
  s=state();pointer(960,350,true,true);s.update(0.016);check(MusicBeatState.opened==null,"background click is ignored");
  s=state();pointer(1198,650,true,true);s.update(0.016);
  check(Type.getClassName(Type.getClass(MusicBeatState.opened))=="states.editors.MasterEditorMenu","former arrow location opens Editors");
  s=state();s.controls.BACK=true;pointer(1198,650,true,true);s.update(0.016);
  check(Type.getClassName(Type.getClass(MusicBeatState.opened))=="states.TitleState","Back still returns to Title and takes priority over Editors click");
  s=state();pointer(-1,300,true,true);s.update(0.016);check(MusicBeatState.opened==null,"click outside the canvas is ignored");
  s=state();s.subState={};pointer(300,300,true,true);s.update(0.016);
  check(MusicBeatState.opened==null && s.model.selected=="story_mode","modal blocks underlying menu input");
  s.subState=null;pointer(300,300);s.update(0.016);check(s.model.selected=="freeplay","hover resumes when modal closes");
  s=state();s.allowMouse=false;pointer(1100,560,true,true);s.update(0.016);
  check(!FlxG.mouse.visible && MusicBeatState.opened==null,"disabled pointer cannot activate a button");
  s.controls.UI_DOWN_P=true;s.update(0.016);s.controls.UI_DOWN_P=false;s.controls.ACCEPT=true;s.update(0.016);
  check(Type.getClassName(Type.getClass(MusicBeatState.opened))=="states.FreeplayState","keyboard Enter remains usable");
  #if mobile
  s=state();var box=MainMenuModel.bounds("editors");FlxG.touches.list=[new flixel.FlxG.TestTouch(box.x+box.width/2,box.y+box.height/2,false)];s.update(0.016);
  check(Type.getClassName(Type.getClass(MusicBeatState.opened))=="states.editors.MasterEditorMenu","direct mobile touch opens Editors");
  s.update(0.016);check(MusicBeatState.switches==1,"held touch cannot open Editors twice");
  s=state();FlxG.touches.list=[new flixel.FlxG.TestTouch(box.x+box.width/2,box.y+box.height/2,true)];s.update(0.016);
  check(MusicBeatState.opened==null,"virtual button touch is not an Editors tap");
  #end
  Sys.println("PASS: "+checks+" production MainMenuState mouse/keyboard checks (display/transition doubles)");
 }
}'''
if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='psych-menu-mouse-') as temporary:
        folder=Path(temporary)
        for name,text in FIXTURES.items():
            if 'extern class' in text:
                import re
                text=text.replace('extern class','class')
                parent='super();' if 'extends flixel.FlxSprite' in text else ''
                text=re.sub(r'public function new\(([^)]*)\);',lambda m:'public function new('+m[1]+') {'+parent+'}',text)
                text=re.sub(r'(public function (?:loadGraphic|makeGraphic)\([^)]*\):FlxSprite);',r'\1 {return this;}',text)
                text=re.sub(r'(public function add\(value:T\):T);',r'\1 {return value;}',text)
                text=re.sub(r'(public function \w+\([^)]*\):Void);',r'\1 {}',text)
            path=folder/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
        for name in ['states/MainMenuState.hx','backend/ui/MainMenuModel.hx']:
            shutil.copy2(ROOT/'source'/name,folder/name)
        (folder/'MouseTests.hx').write_text(TEST)
        for profile in ['desktop','mobile']:
            subprocess.run(['haxe','-cp',str(folder),'-D','MODS_ALLOWED','-D','ACHIEVEMENTS_ALLOWED','-D',profile,'-main','MouseTests','--interp'],check=True)

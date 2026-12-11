#!/usr/bin/env python3
"""Check actual MobileControls placement and touch ownership with display doubles."""
from pathlib import Path
import shutil, subprocess, tempfile, sys

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = {
 'import.hx': '''import flixel.FlxG;import flixel.FlxSprite;import flixel.FlxCamera;import flixel.math.FlxPoint;import flixel.text.FlxText;import flixel.util.FlxColor;import backend.Paths;import backend.ClientPrefs;import states.PlayState;''',
 'flixel/FlxBasic.hx': '''package flixel;class FlxBasic {public var active=true;public var visible=true;public var exists=true;public function new(){}}''',
 'flixel/FlxState.hx': '''package flixel;class FlxState {public var subState:FlxState;public var touchPad:Dynamic=null;public function new(){}public function add(v:Dynamic):Dynamic return v;public function remove(v:Dynamic,b:Bool):Dynamic return v;}''',
 'flixel/FlxG.hx': '''package flixel;class FlxG {public static var width=1280;public static var height=720;public static var state:FlxState;public static var elapsed=0.016;public static var game={ticks:1};public static var signals={postStateSwitch:new Signal(),postUpdate:new Signal()};public static var inputs={add:function(v:Dynamic):Void {}};public static var stage={dispatchEvent:function(v:Dynamic):Void {}};public static var cameras={add:function(c:FlxCamera,b:Bool):Void {}};public static var mouse={pressed:false};public static var touches={list:new Array<flixel.input.touch.FlxTouch>()};public static var gamepads={anyPressed:function(k:Dynamic):Bool {return false;}};public static var keys={pressed:{SHIFT:false},anyPressed:function(k:Array<flixel.input.keyboard.FlxKey>):Bool {return false;}};}class Signal {public function new(){}public function add(f:Dynamic):Void {}}''',
 'flixel/FlxCamera.hx': '''package flixel;class FlxCamera {public var bgColor:Int=0;public function new(){}}''',
 'flixel/FlxSprite.hx': '''package flixel;class FlxSprite {public var x:Float;public var y:Float;public var color:Int;public var antialiasing:Bool;public var width:Float=100;public var height:Float=100;public var frameWidth:Int=100;public var frameHeight:Int=100;public var exists=true;public var visible=true;public var alpha:Float=1;public var cameras:Array<FlxCamera>;public var scale=new Scale();public var scrollFactor=new Scale();public function new(x:Float=0,y:Float=0){this.x=x;this.y=y;}public function loadGraphic(g:Dynamic):FlxSprite return this;public function updateHitbox():Void {width=frameWidth*scale.x;height=frameHeight*scale.y;}public function destroy():Void {}}class Scale {public var x:Float=1;public var y:Float=1;public function new(){}public function set(x:Float=0,y:Float=0):Void {this.x=x;this.y=y;}}''',
 'flixel/math/FlxPoint.hx': '''package flixel.math;class FlxPoint {public var x:Float=0;public var y:Float=0;public function new(){}public static function weak():FlxPoint return new FlxPoint();}''',
 'flixel/input/touch/FlxTouch.hx': '''package flixel.input.touch;class FlxTouch {public var pressed=false;public var justPressed=false;var x:Float;var y:Float;public function new(x:Float,y:Float){this.x=x;this.y=y;}public function getScreenPosition(c:flixel.FlxCamera,p:flixel.math.FlxPoint):flixel.math.FlxPoint {p.x=x;p.y=y;return p;}}''',
 'flixel/text/FlxText.hx': '''package flixel.text;class FlxText extends flixel.FlxSprite {public var text:String;public var alignment:FlxTextAlign;public function new(x:Float,y:Float,w:Float,text:String,size:Int){super(x,y);this.text=text;this.width=w;}public function setFormat(font:String,size:Int,color:Int,align:FlxTextAlign,border:FlxTextBorderStyle,borderColor:Int):Void {}}enum FlxTextAlign {LEFT;CENTER;}enum FlxTextBorderStyle {OUTLINE;}''',
 'flixel/util/FlxColor.hx': '''package flixel.util;class FlxColor {public static inline var WHITE:Int=-1;public static inline var BLACK:Int=-16777216;}''',
 'flixel/util/FlxStringUtil.hx': '''package flixel.util;class FlxStringUtil {public static function formatBytes(v:Dynamic):String return Std.string(v);}''',
 'flixel/input/gamepad/FlxGamepadInputID.hx':'''package flixel.input.gamepad;enum abstract FlxGamepadInputID(Int){var ANY=-2;}''',
 'flixel/input/keyboard/FlxKey.hx': '''package flixel.input.keyboard;enum abstract FlxKey(Int) from Int to Int {var UP=38;var DOWN=40;var LEFT=37;var RIGHT=39;var W=87;var A=65;var S=83;var D=68;var ENTER=13;var SPACE=32;var BACKSPACE=8;var ESCAPE=27;public static function fromString(s:String):Int return s=='X' ? 88 : 89;}''',
 'backend/Paths.hx': '''package backend;class Paths {public static function image(name:String,lib:String=null):String return name;public static function font(name:String):String return name;}''',
 'mobile/objects/TouchPad.hx':'''package mobile.objects;class TouchPad extends mobile.input.MobileInputManager {public var camera:flixel.FlxCamera;}''',
 'mobile/objects/IMobileControls.hx': '''package mobile.objects;typedef IMobileControls = {var instance:mobile.input.MobileInputManager;};''',
 'backend/ui/MenuTouchStyle.hx':'''package backend.ui;class MenuTouchStyle {public static function ownsPoint(pad:Dynamic,x:Float,y:Float):Bool return false;}''',
 'backend/ClientPrefs.hx': '''package backend;class ClientPrefs {public static var data={mobileXKey:'X',mobileYKey:'Y',mobileExtra1Key:'Q',mobileExtra2Key:'E',showFPS:false,controlsAlpha:0.6,antialiasing:true};}''',
 'backend/codename/CodenameCompat.hx': '''package backend.codename;class CodenameCompat {public static var active=false;}''',
 'mobile/backend/MobileButtonPalette.hx': (ROOT/'source/mobile/backend/MobileButtonPalette.hx').read_text(),
 'mobile/backend/MobileData.hx': '''package mobile.backend;class MobileData {public static function layout():Dynamic return null;public static function getButtonsColors():Dynamic return null;}''',
 'mobile/backend/MobileFrameInput.hx': '''package mobile.backend;class MobileFrameInput {public function new(){}}''',
 'mobile/input/MobileInputID.hx': '''package mobile.input;enum abstract MobileInputID(Int) {var LEFT=0;var DOWN=1;var UP=2;var RIGHT=3;var NOTE_LEFT=4;var NOTE_DOWN=5;var NOTE_UP=6;var NOTE_RIGHT=7;var A=8;var B=9;var C=10;var P=11;var I=12;var R=13;var S=14;var EXTRA_1=15;var EXTRA_2=16;var X=17;var Y=18;}''',
 'mobile/input/MobileInputManager.hx': '''package mobile.input;class MobileInputManager extends flixel.FlxBasic {public var members:Array<mobile.objects.TouchButton>=[];public var cameras:Array<flixel.FlxCamera>;public var manualInputUpdate=false;public function add(b:mobile.objects.TouchButton):Void members.push(b);public function destroy():Void {}public function updateTrackedButtons():Void {}public function updateInput(t:Float):Void {}public function checkStatus(id:MobileInputID,s:ButtonsStates):Bool return false;}enum ButtonsStates {PRESSED;}''',
 'mobile/objects/TouchButton.hx': '''package mobile.objects;class TouchButton extends flixel.FlxSprite {public var pressed=false;public var IDs:Array<mobile.input.MobileInputID>;public var label:flixel.FlxSprite;public var statusAlphas:Array<Float>;public var allowSwiping=true;public var multiTouch=false;public function new(x:Float,y:Float,ids:Array<mobile.input.MobileInputID>){super(x,y);IDs=ids;}public function cancelPress():Void pressed=false;}''',
 'mobile/objects/Hitbox.hx': '''package mobile.objects;class Hitbox extends mobile.input.MobileInputManager {public function new(a:Dynamic,b:Dynamic){super();}}''',
 'states/PlayState.hx': '''package states;class PlayState extends flixel.FlxState {public static var instance:PlayState;public var mobileControls:Dynamic;public var inCutscene=false;}''',
 'openfl/events/KeyboardEvent.hx': '''package openfl.events;class KeyboardEvent {public static var KEY_DOWN='down';public static var KEY_UP='up';public function new(a:String,b:Bool,c:Bool,d:Int,e:Int,f:Int,g:Bool,h:Bool,i:Bool){}}''',
 'cpp/vm/Gc.hx': '''package cpp.vm;class Gc {public static inline var MEM_INFO_USAGE=0;public static function memInfo64(id:Int):Float return 0;}''',
}
TEST = '''import mobile.backend.MobileControls as M;import backend.ui.MainMenuModel;import mobile.input.MobileInputID;import flixel.FlxG;import flixel.input.touch.FlxTouch;
@:access(mobile.backend.MobileControls)
class MobileMenuTests {
 static var count=0;
 static function check(ok:Bool,s:String):Void {if(!ok)throw s;count++;}
 static function main():Void {
  FlxG.state=new states.MainMenuState();M.rebuild(FlxG.state,false);
  check(M.manager.members.length==0,'direct-touch menu has no overlapping pad');
  var box=MainMenuModel.bounds('editors');
  for(x in [box.x+1,box.x+box.width/2,box.x+box.width-1])for(y in [box.y+1,box.y+box.height/2,box.y+box.height-1])
   check(!M.ownsMenuTouch(new FlxTouch(x,y)),'Editors touch is not owned by the virtual pad');
  for(b in M.manager.members) {
   check(b.x+b.width<=box.x || box.x+box.width<=b.x || b.y+b.height<=box.y || box.y+box.height<=b.y,'virtual pad leaves Editors completely clear');
   check(M.ownsMenuTouch(new FlxTouch(b.x+b.width/2,b.y+b.height/2)),'virtual button still owns its touch');
  }
  var found=0;for(b in M.manager.members)if(b.IDs.contains(A)||b.IDs.contains(B)) {found++;check(b.x>=0 && b.x+b.width<box.x,'main-menu accept/back stay on screen left of Editors');}
  check(found==0,'direct menu uses its own buttons');
  FlxG.state=new flixel.FlxState();M.rebuild(FlxG.state,false);
  for(b in M.manager.members) {
   check(!b.IDs.contains(X) && !b.IDs.contains(Y),'generic menus never add gray X/Y overlays');
   if(b.IDs.contains(A)){check(b.x==FlxG.width-112,'other menus retain accept position');check(b.color==0xFFF9393F,'accept is Plus red');}
   if(b.IDs.contains(B)){check(b.x==FlxG.width-214,'other menus retain back position');check(b.color==0xFFFFAC49,'back uses the screenshot orange');}
  }
  check(M.ownsMenuTouch(new FlxTouch(1198,650)),'other-menu accept remains directly usable');
  var before=M.manager;FlxG.state.touchPad=new mobile.objects.TouchPad();FlxG.game.ticks++;M.refresh();
  check(M.manager!=before && M.manager.members.length==0,'a late native pad replaces fallback controls instead of duplicating them');
  Sys.println('PASS: '+count+' production mobile menu layout and touch ownership checks');
 }
}'''

def main():
 with tempfile.TemporaryDirectory(prefix='jslice-mobile-menu-') as folder:
  dest=Path(folder)
  fixtures=dict(FIXTURES)
  for name in ['MainMenuState','ModsMenuState','CodenameModsState']:
   fixtures['states/'+name+'.hx']='package states;class '+name+' extends flixel.FlxState {'+('public var directMenuTouch=true;' if name=='MainMenuState' else '')+'}'
  for name,body in fixtures.items():
   p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(body)
  for name in ['mobile/backend/MobileControls.hx','mobile/backend/VirtualKeyboard.hx','mobile/backend/MenuControlVisibility.hx','debug/PerformanceStats.hx','backend/ui/MainMenuModel.hx']:
   source=Path(sys.argv[1]) if len(sys.argv)>1 and name.endswith('/MobileControls.hx') else ROOT/'source'/name
   p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,p)
  (dest/'MobileMenuTests.hx').write_text(TEST)
  subprocess.run(['haxe','-cp',str(dest),'--macro',"allowPackage('cpp')",'--run','MobileMenuTests'],check=True)

if __name__=='__main__':main()

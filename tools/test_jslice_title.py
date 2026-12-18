#!/usr/bin/env python3
"""Exercise the production title input/routing without a native display."""
from pathlib import Path
import shutil, subprocess, tempfile
from test_mainmenu_mouse import FIXTURES, ROOT

TEST = r'''import states.TitleState;import backend.MusicBeatState;import flixel.FlxG;
@:access(states.TitleState)
class TitleTests {
 static var checks=0;
 static function check(ok:Bool,s:String):Void {if(!ok)throw s;checks++;}
 static function state():TitleState {
  MusicBeatState.opened=null;MusicBeatState.switches=0;FlxG.mouse.justPressed=false;
  FlxG.touches.list=[];var s=new TitleState();s.ready=true;return s;
 }
 static function click(s:TitleState,x:Float,y:Float):Void {
  FlxG.mouse.x=x;FlxG.mouse.y=y;FlxG.mouse.justPressed=true;s.update(0.016);
 }
 static function main():Void {
  var s=state();s.controls.ACCEPT=true;s.update(0.016);s.update(0.016);
  check(MusicBeatState.switches==1,'held Enter opens Main Menu exactly once');
  check(Std.isOfType(MusicBeatState.opened,states.MainMenuState),'Enter routes to Main Menu');
  s=state();click(s,650,593);check(MusicBeatState.switches==1,'start panel accepts a click');
  s=state();click(s,40,40);check(MusicBeatState.switches==0,'background click is ignored');
  s=state();s.ready=false;click(s,650,593);check(MusicBeatState.switches==0,'entry grace period rejects carried-over input');
  s=state();s.subState={};click(s,650,593);check(MusicBeatState.switches==0,'modal owns title input');
  #if mobile
  s=state();FlxG.touches.list=[new flixel.FlxG.TestTouch(650,593,false)];s.update(0.016);s.update(0.016);
  check(MusicBeatState.switches==1,'touch opens title once');
  s=state();FlxG.touches.list=[new flixel.FlxG.TestTouch(650,593,true)];s.update(0.016);
  check(MusicBeatState.switches==0,'an owned touch is ignored');
  #end
  #if android
  s=state();FlxG.touches.list=[new flixel.FlxG.TestTouch(1120,660,false)];click(s,1120,660);
  check(MusicBeatState.switches==1,'one Android touch plus its emulated mouse click opens Files once');
  check(Std.isOfType(MusicBeatState.opened,mobile.states.AndroidPermissionsState),'Files routes to the existing Android tools');
  #end
  Sys.println('PASS: '+checks+' production J-slice title input/routing checks');
 }
}'''

def main():
    for profile in ['desktop','android']:
        with tempfile.TemporaryDirectory(prefix='jslice-title-') as folder:
            dest=Path(folder);fixtures=dict(FIXTURES)
            fixtures['flixel/FlxSprite.hx']='package flixel;class FlxSprite {public var x:Float;public var y:Float;public var width:Float=512;public var height:Float=512;public var alpha:Float=1;public var color:Int;public var antialiasing:Bool;public var scrollFactor=new flixel.math.FlxPoint();public var animation:Dynamic={add:function(n:String,f:Array<Int>):Void {},play:function(n:String):Void {}};public function new(x:Float=0,y:Float=0){this.x=x;this.y=y;}public function makeGraphic(w:Int,h:Int,c:Int):FlxSprite {width=w;height=h;return this;}public function loadGraphic(d:Dynamic,a:Bool=false,w:Int=0,h:Int=0):FlxSprite return this;public function setGraphicSize(w:Int,h:Int=0):Void {}public function updateHitbox():Void {}}'
            fixtures['flixel/text/FlxText.hx']='package flixel.text;class FlxText extends flixel.FlxSprite {public var borderSize:Float;public function new(x:Float=0,y:Float=0,w:Float=0,t:String="",s:Int=16){super(x,y);}public function setFormat(f:String,s:Int,c:Int,a:Dynamic,b:FlxTextBorderStyle=null,bc:Int=0):Void {}}enum abstract FlxTextBorderStyle(Int) {var OUTLINE=1;}'
            fixtures['backend/SereinReviewSmoke.hx']='package backend;class SereinReviewSmoke {public static function launchIfRequested():Bool return false;}'
            for tool in ['ChartConverterState','ModConverterState']:
                fixtures['states/editors/'+tool+'.hx']='package states.editors;class '+tool+' extends flixel.FlxState {}'
            fixtures['states/MainMenuState.hx']='package states;class MainMenuState extends flixel.FlxState {}'
            fixtures['backend/Paths.hx']=fixtures['backend/Paths.hx'].replace('public static function sound', 'public static function clearStoredMemory():Void {} public static function clearUnusedMemory():Void {} public static function music(n:String):String return n;public static function sound')
            fixtures['backend/ClientPrefs.hx']=fixtures['backend/ClientPrefs.hx'].replace('public static var data','public static function loadPrefs():Void {} public static var data')
            fixtures['backend/EngineInfo.hx']=fixtures['backend/EngineInfo.hx'].replace('public static var NAME','public static var APP_VERSION="2.0.1"; public static var NAME')
            fixtures['flixel/FlxG.hx']=fixtures['flixel/FlxG.hx'].replace('public static var width','public static var save:Dynamic={data:{}};public static var width')
            fixtures['flixel/text/FlxText.hx']=fixtures['flixel/text/FlxText.hx'].replace('border:FlxTextBorderStyle,borderColor:Int','border:FlxTextBorderStyle=null,borderColor:Int=0')
            fixtures['flixel/text/FlxText.hx']=fixtures['flixel/text/FlxText.hx'].replace('align:Dynamic','align:FlxTextAlign')+'\nenum abstract FlxTextAlign(String) {var LEFT="left";var CENTER="center";}'
            fixtures['backend/Controls.hx']=fixtures['backend/Controls.hx'].replace('public var BACK','public var isInSubstate=false;public var BACK')
            fixtures['flixel/input/keyboard/FlxKey.hx']='package flixel.input.keyboard;enum abstract FlxKey(Int) {var ZERO=0;var NUMPADMINUS=1;var MINUS=2;var NUMPADPLUS=3;var PLUS=4;}'
            fixtures['flixel/addons/transition/FlxTransitionableState.hx']='package flixel.addons.transition;class FlxTransitionableState {public static var skipNextTransIn=false;public static var skipNextTransOut=false;}'
            fixtures['backend/ScriptableState.hx']='package backend;class ScriptableState {public static function tryCreate(n:String,s:flixel.FlxState):flixel.FlxState return s;}'
            fixtures['backend/WindowMode.hx']='package backend;class WindowMode {public static function applyFullscreenPreference(b:Bool):Void {}}'
            fixtures['backend/Language.hx']='package backend;class Language {public static function reloadPhrases():Void {}}'
            fixtures['mobile/backend/MobileData.hx']='package mobile.backend;class MobileData {public static function init():Void {}}'
            fixtures['shaders/ColorblindFilter.hx']='package shaders;class ColorblindFilter {public static function UpdateColors():Void {}}'
            fixtures['states/StoryMenuState.hx']='package states;class StoryMenuState extends flixel.FlxState {public static var weekCompleted:Dynamic;}'
            fixtures['states/FlashingState.hx']='package states;class FlashingState extends flixel.FlxState {public static var leftState=false;}'
            fixtures['mobile/states/AndroidPermissionsState.hx']='package mobile.states;class AndroidPermissionsState extends flixel.FlxState {}'
            fixtures['import.hx']+='import backend.Language;import mobile.backend.MobileData;'
            for name,body in fixtures.items():
                p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(body)
            shutil.copy2(ROOT/'source/states/TitleState.hx',dest/'states/TitleState.hx')
            (dest/'TitleTests.hx').write_text(TEST)
            args=['haxe','-cp',str(dest),'-D',profile]
            if profile=='android':args+=['-D','mobile']
            subprocess.run(args+['-main','TitleTests','--interp'],check=True)

if __name__=='__main__':main()

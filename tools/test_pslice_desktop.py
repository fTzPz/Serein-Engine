#!/usr/bin/env python3
"""Exercise production P-Slice profiles, character resolution and picker input.

Rendering, monitor state and physical input use doubles. Character JSON is read
from real temporary files by the production registry. This does not run Windows.
"""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FILES = {
 'import.hx': '''import backend.ClientPrefs;import backend.Paths;import backend.Mods;
import backend.MusicBeatSubstate;import Core.FlxG;import Core.FlxSprite;import Core.FlxText;
import Core.FlxMath;import Core.FlxColor;import Core.Point as FlxPoint;
import sys.FileSystem;import sys.io.File;using StringTools;''',
 'Core.hx': '''class Core {}
class Point {public var x:Float;public var y:Float;public function new(x:Float=0,y:Float=0){this.x=x;this.y=y;}
public function set(x:Float=0,y:Float=0):Void {this.x=x;this.y=y;}public static function weak():Point return new Point();}
class FlxSprite {public var x:Float;public var y:Float;public var width:Float=300;public var height:Float=300;
public var scale=new Point(1,1);public var scrollFactor=new Point();public var alpha:Float=1;public var color:Int=0;
public var visible=true;public function new(x:Float=0,y:Float=0){this.x=x;this.y=y;}
public function loadGraphic(path:String):FlxSprite return this;
public function makeGraphic(w:Int,h:Int,c:Int):FlxSprite {width=w;height=h;return this;}
public function setGraphicSize(w:Int,h:Int=0):Void {width=w;if(h>0)height=h;}
public function updateHitbox():Void {}public function destroy():Void {}}
enum Align {CENTER;}
class FlxText extends FlxSprite {public var text:String;public var alignment:Align;
public function new(x:Float,y:Float,w:Float,value:String,size:Int){super(x,y);width=w;height=size+8;text=value;}
public function setFormat(font:String,size:Int,color:Int):Void {}}
class FlxMath {public static function bound(v:Float,min:Float,max:Float):Float return Math.max(min,Math.min(max,v));
public static function wrap(v:Int,min:Int,max:Int):Int {var span=max-min+1;return ((v-min)%span+span)%span+min;}}
class FlxColor {public static var WHITE:Int=-1;}
class Mouse {public var x:Float=0;public var y:Float=0;public var visible=false;public var justPressed=false;public var wheel=0;
public function new(){}public function overlaps(s:FlxSprite,c:Dynamic):Bool return x>=s.x && x<s.x+s.width && y>=s.y && y<s.y+s.height;
public function getScreenPosition(c:Dynamic,p:Point):Point {p.set(x,y);return p;}}
class FlxG {public static var width=1280;public static var height=720;public static var camera:Dynamic=null;
public static var mouse=new Mouse();public static var drawFramerate=60;public static var updateFramerate=60;
public static var scaleMode:Dynamic=new flixel.system.scaleModes.RatioScaleMode();
public static var sound={play:function(path:String):Void {}};}
class Controls {public var BACK=false;public var ACCEPT=false;public var UI_UP_P=false;public var UI_DOWN_P=false;
public var UI_LEFT_P=false;public var UI_RIGHT_P=false;public function new() {}}
''',
 'backend/MusicBeatSubstate.hx': '''package backend;class MusicBeatSubstate {public var controls=new Core.Controls();public var closed=0;
public var members:Array<Dynamic>=[];public function new(){}public function create():Void {}public function update(e:Float):Void {}
public function beatHit():Void {}public function destroy():Void {}public function close():Void {closed++;}
public function add<T>(item:T):T {members.push(item);return item;}public function remove(item:Dynamic,splice:Bool):Void {members.remove(item);}}
''',
 'backend/ClientPrefs.hx': '''package backend;class ClientPrefs {public static var saves=0;
public static var data={selectedPlayer:'auto',desktopAutoFPS:false,framerate:60,mobilePerformance:'Custom',
lowQuality:false,antialiasing:true,splashAlpha:0.6,shaders:true,wideScreen:false,showFPS:true,debugDisplay:'Simple'};
public static function saveSettings():Void {saves++;}}
''',
 'backend/Paths.hx': '''package backend;class Paths {public static function getPath(p:String,type:Int):String {
var mod='mods/'+p;return sys.FileSystem.exists(mod)?mod:'assets/shared/'+p;}
public static function getSharedPath():String return 'assets/shared/';
public static function image(p:String):String return p;public static function font(p:String):String return p;
public static function sound(p:String):String return p;public static var TEXT=0;}
''',
 'backend/Mods.hx': '''package backend;class Mods {public static function directoriesWithFile(base:String,p:String):Array<String>
return [base+p,'mods/'+p];}''',
 'backend/Startup.hx': 'package backend;class Startup {public static function mark(v:String):Void {}}',
 'objects/Character.hx': '''package objects;class Character extends Core.FlxSprite {public static var fail=false;
public function new(x:Float,y:Float,id:String,player:Bool){super(x,y);if(fail)throw 'broken preview';}
public function dance():Void {}}
''',
 'openfl/Lib.hx': 'package openfl;class Lib {public static var application={window:{displayMode:{refreshRate:144}}};}',
 'flixel/system/scaleModes/FillScaleMode.hx': 'package flixel.system.scaleModes;class FillScaleMode {public function new(){}}',
 'flixel/system/scaleModes/RatioScaleMode.hx': 'package flixel.system.scaleModes;class RatioScaleMode {public function new(){}}',
 'Main.hx': 'class Main {public static var fpsVar:Dynamic=null;}',
 'DesktopTests.hx': '''import backend.ClientPrefs as C;import backend.PSliceSettings as P;
import backend.CharacterSelection as S;import substates.CharacterSelectSubState as Picker;
@:access(substates.CharacterSelectSubState)
class DesktopTests {
static var count=0;static function check(ok:Bool,message:String):Void {if(!ok)throw message;count++;}
static function main():Void {
var data=C.data;
data.mobilePerformance='Battery';P.profile();
check(data.framerate==60 && !data.desktopAutoFPS && data.lowQuality && !data.antialiasing && data.splashAlpha==0,'battery profile');
check(data.shaders,'battery keeps shader preference');
data.mobilePerformance='Quality';P.profile();
check(data.framerate==144 && data.desktopAutoFPS && !data.lowQuality && data.antialiasing && data.splashAlpha==0.6,'quality restores details after battery');
data.mobilePerformance='Balanced';P.profile();check(data.lowQuality && data.antialiasing && data.shaders,'balanced details');
openfl.Lib.application.window.displayMode.refreshRate=165;P.applyFramerate();
check(data.framerate==165 && Core.FlxG.drawFramerate==165 && Core.FlxG.updateFramerate==165,'165 Hz monitor');
data.framerate=240;P.manualFramerate();check(!data.desktopAutoFPS && Core.FlxG.drawFramerate==240,'manual FPS overrides automatic rate');
data.framerate=700;P.applyFramerate();check(data.framerate==500,'desktop upper limit');
data.framerate=1;P.applyFramerate();check(data.framerate==30,'lower limit');
data.desktopAutoFPS=true;openfl.Lib.application.window.displayMode.refreshRate=0;P.applyFramerate();check(data.framerate==60,'unknown monitor refresh fallback');
data.wideScreen=true;P.applyScale();check(Core.FlxG.scaleMode is flixel.system.scaleModes.FillScaleMode,'wide screen enabled');
data.wideScreen=false;P.applyScale();check(Core.FlxG.scaleMode is flixel.system.scaleModes.RatioScaleMode,'aspect ratio restored');
data.debugDisplay='Off';P.showFPS();check(data.debugDisplay=='Simple','FPS counter can be restored');
check(S.available('bf') && S.available('pico-player') && S.available('custom'),'real character JSON');
check(!S.available('malformed') && !S.available('no-animations') && !S.available('../escape') && !S.available('x/y'),'invalid characters rejected');
var choices=S.choices();check(choices[0]=='auto' && choices[1]=='bf' && choices[2]=='pico-player','base choices');
check(choices.contains('custom') && !choices.contains('custom-dead') && !choices.contains('malformed'),'active mod choices');
data.selectedPlayer='custom';check(S.resolve('bf',false,false)=='custom','Freeplay player override');
check(S.resolve('bf',true,false)=='bf','Story uses chart player');
check(S.resolve('bf',false,true)=='bf','Codename uses chart player');
data.selectedPlayer='missing';check(S.resolve('bf',false,false)=='bf','missing character falls back to chart');
data.selectedPlayer='auto';check(S.resolve('pico-player',false,false)=='pico-player','Auto preserves chart');
var picker=new Picker();picker.create();picker.controls.ACCEPT=true;picker.update(0.2);
check(picker.closed==0 && C.saves==0,'opening input cannot accept immediately');picker.controls.ACCEPT=false;
picker.controls.UI_DOWN_P=true;picker.update(0.016);picker.controls.UI_DOWN_P=false;
check(picker.selected==1,'direction input moves selection');
Core.FlxG.mouse.x=80;Core.FlxG.mouse.y=338;Core.FlxG.mouse.justPressed=true;picker.update(0.016);
check(picker.ids[picker.selected]=='pico-player' && picker.closed==0 && C.saves==0,'mouse row previews without saving');
Core.FlxG.mouse.justPressed=false;Core.FlxG.mouse.wheel=1;picker.update(0.016);Core.FlxG.mouse.wheel=0;
check(picker.selected==1,'mouse wheel navigation');
picker.controls.ACCEPT=true;picker.update(0.016);check(data.selectedPlayer=='bf' && C.saves==1 && picker.closed==1,'accept saves player');
picker.destroy();check(!Core.FlxG.mouse.visible,'previous cursor visibility restored');
var cancel=new Picker();cancel.create();cancel.update(0.2);cancel.controls.UI_DOWN_P=true;cancel.update(0.016);
cancel.controls.UI_DOWN_P=false;cancel.controls.BACK=true;cancel.update(0.016);
check(data.selectedPlayer=='bf' && C.saves==1 && cancel.closed==1,'back discards preview');cancel.destroy();
var click=new Picker();click.create();click.update(0.2);
Core.FlxG.mouse.x=700;Core.FlxG.mouse.y=605;Core.FlxG.mouse.justPressed=true;click.update(0.016);
check(click.closed==1 && C.saves==2,'mouse confirm button');Core.FlxG.mouse.justPressed=false;click.destroy();
objects.Character.fail=true;var broken=new Picker();broken.create();check(broken.preview==null,'broken preview does not close the game');
broken.destroy();objects.Character.fail=false;
Sys.println('PASS: '+count+' production P-Slice desktop profile, character and picker-input checks (display doubles)');
}
}''',
}

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='psych-pslice-desktop-') as temporary:
        dest = Path(temporary)
        # The production source uses the TEXT enum constructor from Paths.
        FILES['import.hx'] += '\nimport backend.Paths.TEXT;\n'
        for name, text in FILES.items():
            path = dest/name; path.parent.mkdir(parents=True, exist_ok=True); path.write_text(text)
        for name in ['backend/PSliceSettings.hx', 'backend/CharacterSelection.hx', 'substates/CharacterSelectSubState.hx']:
            path = dest/name; path.parent.mkdir(parents=True, exist_ok=True); shutil.copy2(ROOT/'source'/name, path)
        good = '{"image":"characters/bf","animations":[{"anim":"idle","name":"idle"}]}'
        for name in ['assets/shared/characters/bf.json', 'assets/shared/characters/pico-player.json',
                     'mods/characters/custom.json', 'mods/characters/custom-dead.json']:
            path = dest/name; path.parent.mkdir(parents=True, exist_ok=True); path.write_text(good)
        (dest/'mods/characters/malformed.json').write_text('{broken')
        (dest/'mods/characters/no-animations.json').write_text('{"image":"x"}')
        subprocess.run(['haxe', '-cp', (ROOT/'.haxelib/tjson/.dev').read_text().strip(), '-cp', str(dest), '-D', 'MODS_ALLOWED', '-main', 'DesktopTests', '--interp'], cwd=dest, check=True)

#!/usr/bin/env python3
"""Run the production settings dashboard with display, persistence and destination adapters.

Exercises actual activation/reset/routing code; does not render the menu or open a
real native dialog. The prompt adapter exposes confirmation to the test explicitly.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from test_mainmenu_mouse import FIXTURES, ROOT

ADAPTERS = {
    'backend/MusicBeatState.hx': '''package backend;
class MusicBeatState extends flixel.FlxState {
 public var controls=new Controls();public var touchPad:Dynamic=null;
 public static var opened:flixel.FlxState=null;public static var switches=0;
 public static function switchState(s:flixel.FlxState):Void {opened=s;switches++;}
 public function closeSubState():Void subState=null;
}''',
    'backend/Controls.hx': '''package backend;class Controls {
 public var ACCEPT=false;public var BACK=false;public var isInSubstate=false;
 public var UI_LEFT_P=false;public var UI_RIGHT_P=false;public var UI_UP_P=false;public var UI_DOWN_P=false;
 public function new() {}
}''',
    'flixel/FlxG.hx': '''package flixel;
class FlxG {
 public static var width=1280;public static var height=720;
 public static var camera:Dynamic={bgColor:0};
 public static var keys:Dynamic={justPressed:{TAB:false,Q:false,E:false}};
 public static var gamepads:Dynamic={firstActive:null};
 public static var mouse:Dynamic={visible:false,pressed:false,justPressed:false,wheel:0,getScreenPosition:function(c:Dynamic,p:flixel.math.FlxPoint):Void {}};
 public static var sound:Dynamic={defaultMusicGroup:{volume:1.0},defaultSoundGroup:{volume:1.0}};
 public static var touches:{list:Array<TestTouch>}={list:[]};
}
class TestTouch {
 public var touchPointID=1;public var justPressed=true;public var justReleased=false;public var owned=false;
 public var x:Float;public var y:Float;
 public function new(x:Float,y:Float) {this.x=x;this.y=y;}
 public function getScreenPosition(c:Dynamic,p:flixel.math.FlxPoint):Void {p.x=x;p.y=y;}
}''',
    'Main.hx': 'class Main {public static var fpsVar:Dynamic=null;}',
    'flixel/math/FlxMath.hx': '''package flixel.math;class FlxMath {
 public static function wrap(value:Int,min:Int,max:Int):Int return min+(value-min+max-min+1)%(max-min+1);
 public static function bound(value:Float,min:Float,max:Float):Float return Math.max(min,Math.min(max,value));
}''',
    'backend/Mods.hx': '''package backend;class Mods {
 public static function mergeAllTextsNamed(path:String):Array<String> return path.indexOf('noteSkins')>=0 ? ['Future','Chip'] : ['Psych','Vanilla'];
}''',
    'options/SereinOptionsPreview.hx': '''package options;class SereinOptionsPreview extends flixel.FlxSprite {
 public var scale=new flixel.math.FlxPoint();
 public function new(x:Float,y:Float) {super(x,y);} public function refresh(key:String,category:String):Void {}
}''',
    'objects/MenuCharacter.hx': '''package objects;class MenuCharacter extends flixel.FlxSprite {
 public var character:String;
 public var frameWidth=200;public var frameHeight=300;
 public var animation:Dynamic={getByName:function(name:String):Dynamic return {}};
 public function new(x:Float,character:String) {super(x);changeCharacter(character);}
 public function changeCharacter(id:String):Void {character=id;}
 public function setGraphicSize(w:Int,h:Int):Void {width=w;height=frameHeight*w/frameWidth;}
 public function updateHitbox():Void {}
}''',
    'backend/serein3d/SceneModelCatalog.hx': '''package backend.serein3d;class SceneModelCatalog {
 public static function normalizeSelection(s:String):String return s;
 public static function choices():Array<String> return ['','models3d/serein-cube.obj'];
 public static function label(s:String):String return s=='' ? 'Scene default' : 'Serein Cube';
}''',
    'states/editors/Scene3DPreviewState.hx': '''package states.editors;class Scene3DPreviewState extends flixel.FlxState {
 public var fromGraphics:Bool;public var dashboard:Bool;
 public function new(a:Bool,b:Bool) {super();fromGraphics=a;dashboard=b;}
}''',
    'flixel/FlxSprite.hx': '''package flixel;
class FlxSprite {
 public var x:Float;public var y:Float;public var width:Float;public var height:Float;
 public var color:Int;public var angle:Float=0;public var alpha:Float=1;public var visible:Bool=true;public var active:Bool=true;public var antialiasing:Bool;
 public var scrollFactor=new flixel.math.FlxPoint();
 public function new(x:Float=0,y:Float=0) {this.x=x;this.y=y;}
 public function makeGraphic(w:Int,h:Int,c:Int):FlxSprite {width=w;height=h;color=c;return this;}
}''',
    'flixel/text/FlxText.hx': '''package flixel.text;
class FlxText extends flixel.FlxSprite {
 public var text:String;public var fieldWidth:Float;
 public var alignment:FlxTextAlign=LEFT;
 public function new(x:Float=0,y:Float=0,w:Float=0,text:String='',size:Int=16) {super(x,y);this.text=text;width=w;}
 public function setFormat(font:String,size:Int,color:Int,align:FlxTextAlign=LEFT):Void {this.color=color;}
}
enum abstract FlxTextAlign(String) {var CENTER='center';var LEFT='left';var RIGHT='right';}''',
    'flixel/addons/ui/FlxInputText.hx': '''package flixel.addons.ui;
class FlxInputText extends flixel.text.FlxText {
 public static var ENTER_ACTION='enter';public var hasFocus=false;public var maxLength=0;
 public var callback:String->String->Void;
 public function new(x:Float,y:Float,w:Float,text:String,size:Int,color:Int,bg:Int) super(x,y,w,text,size);
}''',
    'backend/ClientPrefs.hx': '''package backend;
class ClientPrefs {
 public static var data=new DashboardPreferences();public static var defaultData=new DashboardPreferences();
 public static var saved=0;public static var resets=0;public static var reloaded=0;public static var pacingCalls=0;
 public static function normalizeFPSCounterPrefs():Void {}
 public static function applyFramePacing():Void pacingCalls++;
 public static function saveSettings():Void saved++;
 public static function resetKeys():Void resets++;
 public static function reloadVolumeKeys():Void reloaded++;
}
class DashboardPreferences {
 public var lowQuality=false;public var antialiasing=true;public var shaders=true;
 public var noteSkin='Default';public var splashSkin='Psych';public var noteRGB=true;
 public var musicVolume:Float=1;public var sfxVolume:Float=1;
 public var scene3dEnabled=true;public var scene3dModel='';public var mobileShaderPrecision='High';
 public var fpsCounterMode='Hidden';public var framerateMode='Psych';public var framerate:Int=120;
 public var splashAlpha:Float=0.6;public var hideHud=false;public var timeBarType='Time Left';public var flashing=false;
 public var camZooms=true;public var healthBarAlpha:Float=1;public var controllerMode=false;public var ghostTapping=true;
 public var downScroll=false;public var middleScroll=false;public var opponentStrums=true;public var hitsoundVolume:Float=0;
 public var usePsychFreeplay=true;public var noteOffset:Int=0;
 public function new() {}
}''',
    'states/editors/content/Prompt.hx': '''package states.editors.content;
class Prompt {
 public var title:String;public var confirm:Void->Void;public var cancel:Void->Void;
 public function new(title:String,yes:Void->Void,?no:Void->Void,?yesText:String,?noText:String) {this.title=title;confirm=yes;cancel=no;}
}''',
    'options/OptionsState.hx': '''package options;
class OptionsState extends flixel.FlxState {
 public static var onPlayState=false;public static var returnToDashboard=false;
 public static function clearSubstateTransition():Void {}
 public var requested:String;public var dashboard:Bool;public var variable:String;
 public function new(?option:String,dashboard:Bool=false,?variable:String) {super();requested=option;this.dashboard=dashboard;this.variable=variable;}
}''',
    'states/MainMenuState.hx': 'package states;class MainMenuState extends flixel.FlxState {}',
    'states/PlayState.hx': 'package states;class PlayState extends flixel.FlxState {public static var SONG:Dynamic;}',
    'backend/StageData.hx': 'package backend;class StageData {public static function loadDirectory(song:Dynamic):Void {}}',
    'states/LoadingState.hx': '''package states;class LoadingState {
 public static function loadAndSwitchState(state:flixel.FlxState):Void backend.MusicBeatState.switchState(state);
}''',
    'states/ModsMenuState.hx': 'package states;class ModsMenuState extends flixel.FlxState {public var returnToOptions=false;}',
    'states/editors/CodenamePsychConverterState.hx': 'package states.editors;class CodenamePsychConverterState extends flixel.FlxState {public var returnToOptions=false;}',
    'states/editors/NoteSplashEditorState.hx': 'package states.editors;class NoteSplashEditorState extends flixel.FlxState {public var returnToOptions=false;}',
}

HARNESS = r'''import states.SereinOptionsState;
import backend.ClientPrefs;
import backend.ClientPrefs.DashboardPreferences;
import backend.MusicBeatState;
import states.editors.content.Prompt;
@:access(states.SereinOptionsState)
class DashboardRegressions {
 static var checks=0;static var failures:Array<String>=[];
 static function check(ok:Bool,message:String):Void {checks++;if(!ok){failures.push(message);Sys.println('FAIL: '+message);}}
 static function state():SereinOptionsState {
  ClientPrefs.data=new DashboardPreferences();ClientPrefs.defaultData=new DashboardPreferences();
  ClientPrefs.saved=0;MusicBeatState.opened=null;MusicBeatState.switches=0;
  SereinOptionsState.lastCategory=0;SereinOptionsState.lastSelected=0;
  flixel.FlxG.keys.justPressed={TAB:false,Q:false,E:false};
  flixel.FlxG.touches.list=[];
  var s=new SereinOptionsState();s.create();return s;
 }
 static function select(s:SereinOptionsState,category:Int,key:String,kind:String):Void {
  s.categoryChange(category);
  for(i in 0...s.visibleRows.length) if(s.visibleRows[i].data.key==key && s.visibleRows[i].data.kind==kind) {s.selected=i;return;}
  throw 'Fixture setting not found: '+key+'/'+kind;
 }
 static function main():Void {
  var s=state();select(s,1,'framerate','slider');s.activate(1);
  check(Reflect.field(s,'directMenuTouch')==true,'MobileControls direct-touch contract suppresses overlapping fallback D-pad');
  check(ClientPrefs.data.framerate==135 && Type.typeof(Reflect.field(ClientPrefs.data,'framerate'))==TInt,'dashboard stores integer framerate, not floating Dynamic');
  check(ClientPrefs.saved==1 && ClientPrefs.pacingCalls>0,'one activation persists and applies settings');
  select(s,0,'noteOffset','slider');s.activate(-1);check(ClientPrefs.data.noteOffset==-5,'input offset decrement uses actual dashboard integer row');
  select(s,2,'healthBarAlpha','slider');s.activate(-1);check(ClientPrefs.data.healthBarAlpha==0.9,'opacity row decrements by declared step');
  select(s,1,'antialiasing','toggle');s.activate(1);check(!ClientPrefs.data.antialiasing,'toggle activation changes selected value');
  s.resetCategory();var prompt:Prompt=cast s.subState;
  check(!ClientPrefs.data.antialiasing && ClientPrefs.data.framerate==135,'reset requires prompt confirmation before mutation');
  prompt.confirm();s.closeSubState();
  check(ClientPrefs.data.antialiasing && ClientPrefs.data.framerate==120,'confirmed category reset restores actual defaults');
  check(ClientPrefs.data.noteOffset==-5 && ClientPrefs.data.healthBarAlpha==0.9,'category reset preserves settings from other categories');
  check(Type.typeof(Reflect.field(ClientPrefs.data,'framerate'))==TInt,'reset retains default Int preference type');

  s=state();ClientPrefs.data.splashAlpha=0.2;select(s,2,'splashAlpha','splashToggle');s.activate(1);
  check(ClientPrefs.data.splashAlpha==0,'splash toggle disables without losing remembered opacity');
  s.categoryChange(1);s.resetCategory();prompt=cast s.subState;prompt.confirm();s.closeSubState();
  select(s,2,'splashAlpha','splashToggle');s.activate(1);
  check(ClientPrefs.data.splashAlpha==0.2,'unrelated category reset preserves remembered splash opacity');
  s.resetCategory();prompt=cast s.subState;prompt.confirm();s.closeSubState();
  check(ClientPrefs.data.splashAlpha==0.6,'visual category reset restores default splash opacity');

  s=state();s.query='unmatched value';s.refresh();var saved=ClientPrefs.saved;s.activate(1);s.move(1);
  check(s.visibleRows.length==0 && ClientPrefs.saved==saved,'empty search results accept navigation without mutation');
  s.searchInput.hasFocus=true;s.back();check(!s.searchInput.hasFocus && !s.leaving,'Back first exits search focus');
  s.back();check(s.query=='' && !s.leaving,'next Back clears search query');
  s.back();check(s.pickerOpen && !s.searchInput.active && !s.leaving,'Back from settings returns to category picker');
  s.back();s.back();check(MusicBeatState.switches==1 && Std.isOfType(MusicBeatState.opened,states.MainMenuState),'final Back routes once to MainMenu');

  for(route in ['Controls','Note Colors','Visuals','Adjust Delay and Combo','Advanced']) {
   s=state();s.openAction(s.action('test',route,'test',route=='Visuals'?'splashSkin':null));
   var menu:options.OptionsState=cast MusicBeatState.opened;
   check(Std.isOfType(menu,options.OptionsState) && menu.dashboard && menu.requested==(route=='Advanced'?null:route),'dashboard routes native options section '+route);
   if(route=='Visuals') check(menu.variable=='splashSkin','skin shortcut carries exact option variable');
  }
  s=state();s.openAction(s.action('test','Mods','test'));
  check(Std.isOfType(MusicBeatState.opened,states.ModsMenuState) && (cast MusicBeatState.opened:states.ModsMenuState).returnToOptions,'Mods route returns to dashboard');
  s=state();s.openAction(s.action('test','Converter','test'));
  check(Std.isOfType(MusicBeatState.opened,states.editors.CodenamePsychConverterState) && (cast MusicBeatState.opened:states.editors.CodenamePsychConverterState).returnToOptions,'converter route returns to dashboard');
  s=state();s.openAction(s.action('test','SplashEditor','test'));
  check(Std.isOfType(MusicBeatState.opened,states.editors.NoteSplashEditorState) && (cast MusicBeatState.opened:states.editors.NoteSplashEditorState).returnToOptions,'splash editor route returns to dashboard');
  s=state();var before=ClientPrefs.resets;s.openAction(s.action('test','ResetBindings','test'));
  check(ClientPrefs.resets==before && !s.leaving,'binding reset waits for confirmation without leaving dashboard');
  prompt=cast s.subState;prompt.confirm();check(ClientPrefs.resets==before+1 && ClientPrefs.reloaded>0,'confirmed binding reset reloads volume shortcuts');
  s.controls.ACCEPT=true;var saves=ClientPrefs.saved;s.update(0.016);
  check(ClientPrefs.saved==saves,'open prompt blocks dashboard input');

  s=state();select(s,1,'antialiasing','toggle');s.controls.ACCEPT=true;s.update(0.016);
  check(ClientPrefs.data.antialiasing && ClientPrefs.saved==0,'entry delay consumes the ACCEPT used to open settings');
  s.controls.ACCEPT=false;s.update(0.2);s.searchInput.hasFocus=true;
  s.controls.ACCEPT=true;s.update(0.016);
  check(ClientPrefs.data.antialiasing && ClientPrefs.saved==0,'focused text input never activates the selected setting');
  s.searchInput.text='Anti-Aliasing';
  s.searchInput.callback(s.searchInput.text,flixel.addons.ui.FlxInputText.ENTER_ACTION);
  s.update(0.016);
  check(!s.searchInput.hasFocus && ClientPrefs.data.antialiasing && ClientPrefs.saved==0,'search ENTER ends focus without reusing ACCEPT on the first result');
  s.controls.ACCEPT=false;s.update(0.2);s.controls.ACCEPT=true;s.update(0.016);
  check(!ClientPrefs.data.antialiasing && ClientPrefs.saved==1,'fresh ACCEPT after search delay changes the matched setting once');
  s.closeSubState();s.update(0.016);
  check(!ClientPrefs.data.antialiasing && ClientPrefs.saved==1,'substate return consumes the confirmation key before settings resume');
  s=state();s.pointer(420,140);
  check(s.category==1 && s.header.text=='Video','next category opens Video from Gameplay');
  s.pointer(420,140);
  check(s.category==2 && s.header.text=='Customize','Customize includes the appearance and audio sections');
  select(s,2,'musicVolume','slider');s.activate(-1);
  check(ClientPrefs.data.musicVolume==0.95 && flixel.FlxG.sound.defaultMusicGroup.volume==0.95,'music volume applies to real settings runtime immediately');
  select(s,2,'sfxVolume','slider');s.activate(-1);
  check(ClientPrefs.data.sfxVolume==0.95 && flixel.FlxG.sound.defaultSoundGroup.volume==0.95,'sound-effects volume applies immediately');
  s=state();select(s,2,'noteSkin','choice');s.activate(1);
  check(ClientPrefs.data.noteSkin=='Future','skin changes directly in tab');
  s.resetCategory();prompt=cast s.subState;prompt.confirm();s.closeSubState();
  check(ClientPrefs.data.noteSkin=='Default','tab reset restores note skin');
  s=state();s.categoryChange(0);s.scrollBy(100);
  check(s.selected==s.visibleRows.length-1 && s.offset>0,'long category scroll reaches final row');
  s.scrollBy(-100);check(s.selected==0 && s.offset==0,'scroll clamps at first row');
  s.scrollbarAt(900);check(s.offset==s.visibleRows.length-SereinOptionsState.ROW_COUNT,'scrollbar reaches final page');
  s.categoryChange(2);var old=ClientPrefs.data.splashAlpha;s.pointer(200,240);
  check(ClientPrefs.data.splashAlpha==0 && old>0,'tap on toggle row changes it once');
  s=state();s.navigationDelay=0;flixel.FlxG.keys.justPressed.TAB=true;s.update(0.016);
  check(s.searchInput.hasFocus,'Tab focuses search from the full-width list');
  s=state();select(s,1,'scene3dModel','choice');s.activate(1);
  check(ClientPrefs.data.scene3dModel=='models3d/serein-cube.obj','3D model cycles directly in Graphics');
  s.activate(1,true);var viewer:states.editors.Scene3DPreviewState=cast MusicBeatState.opened;
  check(viewer.fromGraphics && viewer.dashboard,'Accept on 3D model opens viewer with correct return route');
  s=state();s.showCategoryPicker(true);
  check(s.categories.length==4 && s.pickerCurrent.text=='Gameplay','carousel starts with four primary categories and Gameplay selected');
  s.pointer(200,300);
  check(s.pickerCurrent.text=='Accessibility' && s.pickerOpen && s.pickerShift<0,'left portrait wraps with a directional slide');
  s.update(0.2);
  check(s.pickerShift==0,'carousel slide settles on the selected portrait');
  check(s.pickerPortraits[1].character=='senpai' && s.pickerPortraits[1].visible && s.pickerPortraits[1].active,'selected category animates its portrait');
  check(s.pickerPortraits[0].active && s.pickerPortraits[2].active,'adjacent portraits also play their own idle animations');
  ClientPrefs.data.lowQuality=true;s.refreshPicker();
  check(s.pickerPortraits[1].visible && !s.pickerPortraits[1].active,'Low Quality keeps a still portrait');
  ClientPrefs.data.lowQuality=false;
  s.pointer(650,300);
  check(!s.pickerOpen && s.searchInput.active && s.header.text=='Accessibility','center portrait opens the selected settings');
  check(!s.pickerPortraits[1].visible && !s.pickerPortraits[1].active,'closed picker stops rendering and updating its portrait');
  #if mobile
  s=state();s.categoryChange(2);s.navigationDelay=0;
  var touch=new flixel.FlxG.TestTouch(750,240);flixel.FlxG.touches.list=[touch];s.update(0.016);
  check(ClientPrefs.data.splashAlpha==0.6,'touch-down does not mutate a value before swipe detection');
  touch.justPressed=false;touch.y=150;s.update(0.016);touch.justReleased=true;s.update(0.016);
  check(ClientPrefs.data.splashAlpha==0.6 && s.touchId==-1,'swipe over a toggle scrolls without toggling');
  s.categoryChange(2);touch=new flixel.FlxG.TestTouch(750,240);flixel.FlxG.touches.list=[touch];s.update(0.016);
  touch.justPressed=false;touch.justReleased=true;s.update(0.016);
  check(ClientPrefs.data.splashAlpha==0,'tap release changes toggle once');
  flixel.FlxG.touches.list=[];s.update(0.016);
  touch=new flixel.FlxG.TestTouch(750,240);flixel.FlxG.touches.list=[touch];s.update(0.016);
  flixel.FlxG.touches.list=[];s.update(0.016);
  check(s.touchId==-1,'cancelled touch releases capture so the next tap works');
  #end
  Sys.println('RESULT: '+checks+' dashboard checks, '+failures.length+' failures; display/persistence/routes are adapters.');
  if(failures.length>0) Sys.exit(1);
 }
}'''

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='serein-dashboard-') as folder:
        dest = Path(folder)
        for name, body in {**FIXTURES, **ADAPTERS, 'DashboardRegressions.hx': HARNESS}.items():
            path = dest / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(body)
        for name in ['states/SereinOptionsState.hx','backend/SettingsValue.hx','backend/SettingsRuntime.hx']:
            path = dest/name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT/'source'/name,path)
        for profile in ['desktop','mobile']:
            subprocess.run([args.haxe,'-cp',str(ROOT/'shared'),'-cp',str(dest),'-D','MODS_ALLOWED','-D','SEREIN_3D','-D',profile,'--run','DashboardRegressions'],cwd=dest,check=True)


if __name__ == '__main__':
    main()

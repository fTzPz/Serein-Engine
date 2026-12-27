#!/usr/bin/env python3
"""Exercise production platform gates under Haxe desktop and Android defines.

Runs the entire production Controls class and verbatim constructor/method/menu
blocks from the real source. Input devices, graphics and state destinations are
adapters. No expected branch logic is reimplemented by the fixtures. This is not
a rendered Windows/Android test or a native build.
"""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def balanced(text, begin, opening='{', closing='}'):
    start = text.index(opening, begin)
    depth = 0
    quote = None
    comment = None
    i = start
    while i < len(text):
        char = text[i]
        pair = text[i:i + 2]
        if comment == 'line':
            if char == '\n':
                comment = None
        elif comment == 'block':
            if pair == '*/':
                comment = None
                i += 1
        elif quote:
            if char == '\\':
                i += 1
            elif char == quote:
                quote = None
        elif pair in ('//', '/*'):
            comment = 'line' if pair == '//' else 'block'
            i += 1
        elif char in ('"', "'"):
            quote = char
        elif char == opening:
            depth += 1
        elif char == closing:
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    raise ValueError('Unbalanced production block')


def method(text, marker):
    start = text.index(marker)
    return text[start:balanced(text, start)]


ADAPTERS = {
    'import.hx': '''import backend.Controls;import backend.ClientPrefs;import backend.MusicBeatState;import backend.MusicBeatSubstate;
import mobile.objects.TouchPad;import mobile.objects.TouchButton;import mobile.objects.Hitbox;import mobile.objects.IMobileControls;
import mobile.input.MobileInputID;import mobile.input.MobileInputManager;import mobile.input.MobileInputManager.ButtonsStates;
import mobile.backend.MobileData;import mobile.backend.MobileData.ExtraActions;import Core.Point;import Core.Point as FlxPoint;import Core.FlxG;import Core.FlxCamera;
import Core.CoolUtil;import Core.Language;import Core.FlxDestroyUtil;import Core.FixtureState;import backend.Mods;using StringTools;''',
    'Core.hx': '''class Core {}
class Point {public var x:Float=0;public var y:Float=0;public function new(){}public function set(x:Float=0,y:Float=0):Void {this.x=x;this.y=y;}}
class FixtureState {public var members:Array<Dynamic>=[];public function new(){}public function add<T>(o:T):T {members.push(o);return o;}public function remove<T>(o:T):T {members.remove(o);return o;}}
class FlxCamera {public var bgColor:Dynamic={alpha:255};public function new(){}}
class CameraList {public var list:Array<FlxCamera>=[];public function new(){}public function add(c:FlxCamera,d:Bool):Void list.push(c);public function remove(c:FlxCamera,?destroy:Bool=true):Void list.remove(c);}
class Device {
 public var down:Array<Int>=[];public var held:Array<Int>=[];public var up:Array<Int>=[];public function new(){}
 public function anyJustPressed(keys:Array<Int>):Bool return keys!=null && Lambda.exists(keys,k->down.contains(k));
 public function anyPressed(keys:Array<Int>):Bool return keys!=null && Lambda.exists(keys,k->held.contains(k));
 public function anyJustReleased(keys:Array<Int>):Bool return keys!=null && Lambda.exists(keys,k->up.contains(k));
}
class Gamepad {
 public var down:Array<Int>=[];public var held:Array<Int>=[];public var up:Array<Int>=[];public function new(){}
 public function anyJustPressed(key:Int):Bool return down.contains(key);
 public function anyPressed(key:Int):Bool return held.contains(key);
 public function anyJustReleased(key:Int):Bool return up.contains(key);
}
class FlxG {
 public static var width=1280;public static var height=720;public static var keys=new Device();public static var gamepads=new Gamepad();
 public static var cameras=new CameraList();public static var mouse={visible:true};
 public static var android={justPressed:{BACK:false},pressed:{BACK:false},justReleased:{BACK:false}};
 public static var sound={muteKeys:[],volumeDownKeys:[],volumeUpKeys:[]};
}
class CoolUtil {public static function colorFromString(s:String):Int return 0;}
class Language {public static function getPhrase(key:String,text:String,?args:Array<Dynamic>):String return text;}
class FlxDestroyUtil {public static function destroy<T>(value:T):T return null;}
''',
    'flixel/input/keyboard/FlxKey.hx': 'package flixel.input.keyboard;enum abstract FlxKey(Int) from Int to Int { var SPACE = 32; var SHIFT = 16; }',
    'flixel/input/gamepad/FlxGamepadInputID.hx': 'package flixel.input.gamepad;typedef FlxGamepadInputID=Int;',
    'flixel/input/gamepad/FlxGamepadButton.hx': 'package flixel.input.gamepad;class FlxGamepadButton {}',
    'flixel/input/gamepad/mappings/FlxGamepadMapping.hx': 'package flixel.input.gamepad.mappings;class FlxGamepadMapping {}',
    'flixel/system/macros/FlxMacroUtil.hx': '''package flixel.system.macros;
class FlxMacroUtil {macro public static function buildMap(name:String,invert:Bool=false):haxe.macro.Expr return macro new Map();}''',
    'flixel/util/FlxSignal.hx': '''package flixel.util;
class FlxTypedSignal<T> {public function new(){}public function destroy():Void {}public function add(fn:T):Void {}}''',
    'backend/MusicBeatState.hx': '''package backend;
class MusicBeatState extends BaseMusicBeatState {
 public static var current:Dynamic=null;public static var opened:Dynamic=null;public static var switches=0;
 public static function getState():Dynamic return current;
 public static function switchState(s:Dynamic):Void {opened=s;switches++;}
}''',
    'backend/MusicBeatSubstate.hx': '''package backend;
class MusicBeatSubstate extends BaseMusicBeatSubstate {public static var instance:Dynamic=null;}''',
    'backend/ScriptableState.hx': 'package backend;class ScriptableState {public static function tryCreate(n:String,s:Dynamic):Dynamic return s;}',
    'mobile/states/AndroidPermissionsState.hx': 'package mobile.states;class AndroidPermissionsState {public function new(){}}',
    'mobile/backend/MobileControls.hx': '''package mobile.backend;
class MobileControls {public static var result=false;public static var calls=0;
 public static function check(key:String,state:ButtonsStates):Bool {calls++;return result;}}''',
    'mobile/backend/MenuControlVisibility.hx': 'package mobile.backend;class MenuControlVisibility {public function new(){}}',
    'mobile/backend/MobileScaleMode.hx': 'package mobile.backend;class MobileScaleMode {}',
    'mobile/backend/MobileData.hx': '''package mobile.backend;
typedef Mode={buttons:Array<{button:String,x:Float,y:Float,graphic:String,color:String}>};
class MobileData {
 public static var dpadModes:Map<String,Mode>=[];public static var actionModes:Map<String,Mode>=[];
 public static var extraActions:Map<String,ExtraActions>=['None'=>NONE];public static var mode=3;
 public static function getTouchPadCustom(p:TouchPad):TouchPad return p;
 public static function setButtonsColors<T>(p:T):T return p;
}
enum ExtraActions {NONE;SINGLE;DOUBLE;}
''',
    'mobile/input/MobileInputManager.hx': '''package mobile.input;
class MobileInputManager {
 public var members:Array<TouchButton>=[];public var active=true;public var visible=true;public var alpha:Float=1;
 public var scrollFactor=new Point();public var cameras:Array<FlxCamera>=[];public var tracked=0;
 public function new(){}public function add(b:TouchButton):TouchButton {members.push(b);return b;}
 public function updateTrackedButtons():Void tracked++;
 public function anyPressed(keys:Array<MobileInputID>):Bool return Lambda.exists(members,b->b.pressed);
 public function anyJustPressed(keys:Array<MobileInputID>):Bool return Lambda.exists(members,b->b.justPressed);
 public function anyJustReleased(keys:Array<MobileInputID>):Bool return Lambda.exists(members,b->b.justReleased);
}
enum ButtonsStates {JUST_PRESSED;PRESSED;JUST_RELEASED;}
''',
    'mobile/objects/TouchButton.hx': '''package mobile.objects;
class TouchButton {
 public var IDs:Array<MobileInputID>;public var pressed=false;public var justPressed=false;public var justReleased=false;
 public var x:Float;public var y:Float;public var width:Float=0;public var height:Float=0;
 public var frameWidth:Float=100;public var frameHeight:Float=100;public var scale=new Point();public var visible=true;public var exists=true;
 public function new(x:Float=0,y:Float=0,?ids:Array<MobileInputID>){this.x=x;this.y=y;IDs=ids;}
 public function updateHitbox():Void {}public function setPosition(x:Float,y:Float):Void {this.x=x;this.y=y;}
}
''',
    'states/TitleState.hx': '''package states;class TitleState {
 public static var muteKeys=[48];public static var volumeDownKeys=[45];public static var volumeUpKeys=[43];
}''',
    'backend/ClientPrefs.hx': '''package backend;class ClientPrefs {
 public static var data={controlsAlpha:0.6,extraButtons:'None',hitboxPos:false,noteSkin:'Default',splashSkin:'Psych',noteRGB:true};
 public static var defaultData={noteSkin:'Default',splashSkin:'Psych'};
 public static var keyBinds:Map<String,Array<Int>>=['accept'=>[13],'back'=>[27],'note_left'=>[65], 'p2_note_left'=>[37]];
 public static var gamepadBinds:Map<String,Array<Int>>=['accept'=>[0],'back'=>[1],'note_left'=>[2]];
 public static var mobileBinds:Map<String,Array<MobileInputID>>=['accept'=>[A],'back'=>[B],'note_left'=>[NOTE_LEFT]];
__VOLUME_METHOD__
}''',
    'backend/Mods.hx': '''package backend;class Mods {
 public static function mergeAllTextsNamed(path:String):Array<String> return path.indexOf('noteSkins')>=0 ? ['Future','Chip'] : ['Psych','Vanilla'];
}''',
    'Probes.hx': '''class Probes {}
class SongEndProbe {
 public var endingSong=false;public var videoFailurePending=false;
 public var mobileControls:IMobileControls;public var touchPad:TouchPad;public var stagePreviewMode=false;
 public var editorReturns=0;public function new(){}function openChartEditor():Void editorReturns++;
__END_METHOD__
}
class AdvancedMenuProbe {public function new(){}
__OPTIONS_FIELD__
 public function entries():Array<String> return options;
}
class DashboardProbe {
 public var pages:Array<Array<Dynamic>>=[];public function new(){__DASHBOARD_PAGES__}
__SKIN_CHOICES__
 function item(name:String,key:String,kind:String,help:String):Dynamic return {name:name,key:key,kind:kind};
 function slider(name:String,key:String,help:String,min:Float,max:Float,step:Float,integer:Bool=false):Dynamic return {name:name,key:key};
 function choices(name:String,key:String,options:Array<String>,help:String):Dynamic return {name:name,key:key};
 function action(name:String,target:String,help:String,?variable:String):Dynamic return {name:name,target:target};
}
@:access(states.TitleState)
class TitleProbe {public var leaving=false;public function new(){}
__TITLE_POINTER__
 public function click(x:Float,y:Float):Bool return handlePointer(x,y);
}
class CodenameProbe {
 public var platform=0;public var platformTitle={text:''};public var info={text:''};public var routes=0;
 public function new(){refresh();}function back():Void routes=-1;function openConverter():Void routes=1;
__CODENAME_REFRESH__
__CODENAME_POINTER__
 public function click(x:Float,y:Float):Void pointer(x,y);
}
''',
}

HARNESS = r'''import backend.Controls;
import mobile.backend.MobileControls;
import Probes.AdvancedMenuProbe;import Probes.DashboardProbe;import Probes.SongEndProbe;
import Probes.TitleProbe;import Probes.CodenameProbe;
class PlatformGateRegression {
 static var checks=0;
 static function check(value:Bool,why:String):Void {checks++;if(!value)throw why;}
 static function main():Void {
  var c=Controls.instance=new Controls();
  ClientPrefs.data.controlsAlpha=0.6;
  #if mobile check(c.mobileC,'Android retains touch input hints');
  #else check(!c.mobileC,'Windows ignores saved mobile controls opacity'); #end
  ClientPrefs.toggleVolumeKeys();
  #if mobile check(FlxG.sound.muteKeys.length==0,'Android keeps touch-mode volume behavior');
  #else check(FlxG.sound.muteKeys[0]==48 && FlxG.sound.volumeDownKeys[0]==45 && FlxG.sound.volumeUpKeys[0]==43,'desktop keyboard volume shortcuts survive imported mobile preferences'); #end
  ClientPrefs.toggleVolumeKeys(false);check(FlxG.sound.muteKeys.length==0,'text binding can still disable volume shortcuts');
  ClientPrefs.data.controlsAlpha=0;check(!c.mobileC,'zero-opacity touch hint mode remains disabled');ClientPrefs.data.controlsAlpha=1;
  #if !mobile check(!c.mobileC,'even full-opacity mobile save cannot enable desktop touch hints'); #end

  FlxG.keys.down=[13];check(c.ACCEPT && !c.controllerMode,'keyboard Accept remains active');FlxG.keys.down=[];
  FlxG.keys.held=[65];check(c.NOTE_LEFT,'keyboard held lane remains active');FlxG.keys.held=[];
  FlxG.keys.up=[65];check(c.NOTE_LEFT_R,'keyboard lane release remains active');FlxG.keys.up=[];
  FlxG.gamepads.down=[0];check(c.ACCEPT && c.controllerMode,'gamepad Accept remains active');FlxG.gamepads.down=[];
  FlxG.gamepads.held=[2];check(c.NOTE_LEFT,'gamepad hold remains active');FlxG.gamepads.held=[];
  FlxG.gamepads.up=[2];check(c.NOTE_LEFT_R,'gamepad release remains active');FlxG.gamepads.up=[];
  MobileControls.result=true;MobileControls.calls=0;
  #if mobile
  check(c.ACCEPT && c.NOTE_LEFT && c.NOTE_LEFT_R && MobileControls.calls==3,'Android still polls the frame-based mobile manager');
  #else
  check(!c.ACCEPT && !c.NOTE_LEFT && !c.NOTE_LEFT_R && MobileControls.calls==0,'desktop cannot consume injected mobile inputs');
  #end
  MobileControls.result=false;
  c.setTemporaryKeyboardBind('note_left',[90]);FlxG.keys.held=[90];
  check(c.NOTE_LEFT,'temporary gameplay key bindings still work');c.clearTemporaryGameplayBinds();FlxG.keys.held=[];
  #if android FlxG.android.justPressed.BACK=true;check(c.BACK,'Android native Back remains active');FlxG.android.justPressed.BACK=false; #end

  // No mobile layout is initialized on desktop. The old constructor throws here.
  #if !mobile
  var dormant=new TouchPad('NOT_A_MOBILE_LAYOUT','NOT_A_MOBILE_LAYOUT');
  check(dormant.members.length==0 && !dormant.visible && !dormant.active,'desktop pads create no rendered/updated buttons and require no mobile JSON');
  check(dormant.buttonA!=null && !dormant.buttonA.justPressed && !dormant.buttonB.pressed,'legacy direct button reads remain safe and inactive');
  check(TouchPad.graphicLoads==0,'desktop pad does not request mobile graphics');
  #end
  MobileData.dpadModes.set('UP_DOWN',{buttons:[{button:'buttonUp',x:0,y:0,graphic:'UP',color:'white'},{button:'buttonDown',x:0,y:0,graphic:'DOWN',color:'white'}]});
  MobileData.actionModes.set('A_B',{buttons:[{button:'buttonA',x:0,y:0,graphic:'A',color:'white'},{button:'buttonB',x:0,y:0,graphic:'B',color:'white'}]});
  var pad=new TouchPad('UP_DOWN','A_B');var hitbox=new Hitbox();
  #if mobile
  check(pad.members.length==4 && pad.active && pad.visible && TouchPad.graphicLoads==4,'Android constructs the requested menu layout');
  check(hitbox.members.length==4 && hitbox.active && hitbox.visible,'Android keeps four gameplay hit zones');
  #else
  check(pad.members.length==0 && hitbox.members.length==0 && Hitbox.graphicLoads==0,'Windows creates neither touch panel nor hitbox graphics');
  #end
  for(owner in [new backend.BaseMusicBeatState(),new backend.BaseMusicBeatSubstate()]) {
   var state:Dynamic=owner;var cameras=FlxG.cameras.list.length;
   state.addTouchPad('UP_DOWN','A_B');state.addTouchPadCamera();state.addMobileControls();
   var originalPad=state.touchPad;var originalControls=state.mobileControls==null ? null : state.mobileControls.instance;var cameraCount=FlxG.cameras.list.length;
   state.addTouchPad('UP_DOWN','A_B');state.addTouchPadCamera();state.addMobileControls();
   #if mobile
   check(state.members.indexOf(originalPad)<0 && state.members.indexOf(originalControls)<0,'replacing controls removes the previous native groups');
   check(FlxG.cameras.list.length==cameraCount,'replacing controls retains one camera per owner');
   #end
   #if mobile
   check(state.members.length==2 && FlxG.cameras.list.length==cameras+2,'mobile state/substate owns both native controls and cameras');
   #else
   check(state.members.length==0 && FlxG.cameras.list.length==cameras && state.touchPadCam==null && state.mobileControls==null,'desktop state/substate adds no touch controls or cameras');
   #end
  }
  var injected=new TouchPad('NONE','NONE');var heldButton=new TouchButton();
  heldButton.pressed=heldButton.justPressed=heldButton.justReleased=true;injected.add(heldButton);
  MusicBeatState.current={touchPad:injected,mobileControls:injected};
  #if mobile check(c.ACCEPT && c.NOTE_LEFT && c.NOTE_LEFT_R,'Android retains per-state touch input');
  #else check(!c.ACCEPT && !c.NOTE_LEFT && !c.NOTE_LEFT_R,'desktop ignores legacy pad injection as well as mobile overlay'); #end
  MusicBeatState.current=null;

  var ending=new SongEndProbe();ending.endSong();check(true,'song completion tolerates absent mobile controls');
  ending.stagePreviewMode=true;
  check(!ending.endSong() && ending.editorReturns==1,'stage preview returns directly to the chart editor');
  ending.stagePreviewMode=false;
  ending.mobileControls=hitbox;ending.touchPad=pad;pad.visible=hitbox.visible=true;ending.endSong();
  #if mobile check(!pad.visible && !hitbox.visible,'Android song completion hides native controls');
  #else check(pad.visible && hitbox.visible,'desktop song completion never dereferences mobile UI'); #end

  var entries=new AdvancedMenuProbe().entries();var pages=new DashboardProbe().pages;
  var mobileShortcut=false;var keyboardShortcut=false;
  for(row in pages[3]) {if(Reflect.field(row,'target')=='Mobile')mobileShortcut=true;if(Reflect.field(row,'target')=='Controls')keyboardShortcut=true;}
  check(entries.contains('Controls') && entries.contains('Graphics') && entries.contains('Gameplay') && keyboardShortcut,'desktop and Android retain general settings and keyboard/gamepad bindings');
  #if mobile check(entries.contains('Mobile') && mobileShortcut,'Android retains both mobile settings routes');
  #else check(!entries.contains('Mobile') && !mobileShortcut,'both Windows options menus exclude mobile settings'); #end

  MusicBeatState.opened=null;MusicBeatState.switches=0;var title=new TitleProbe();
  check(title.click(600,590),'standard title start area remains active');title.click(1100,660);
  #if android check(title.leaving && MusicBeatState.switches==1,'Android retains its storage permissions route');
  #else check(!title.leaving && MusicBeatState.switches==0,'Windows title cannot route to Android storage permissions'); #end
  var codename=new CodenameProbe();codename.click(700,250);
  #if mobile check(codename.platform==1 && codename.info.text.indexOf('codename/android/')>=0,'mobile Codename browser retains Android storage instructions');
  #else check(codename.platform==0 && codename.info.text.indexOf('codename/android/')<0,'desktop Codename browser cannot select mobile storage instructions'); #end
  codename.click(200,530);check(codename.routes==1,'Codename conversion remains reachable on both targets');
  Sys.println('PASS: '+checks+' production desktop/Android platform-gating checks; devices/graphics/destinations are adapters.');
 }
}'''


def generate(dest):
    files = dict(ADAPTERS)
    source = ROOT / 'source'
    prefs = (source / 'backend/ClientPrefs.hx').read_text()
    files['backend/ClientPrefs.hx'] = files['backend/ClientPrefs.hx'].replace(
        '__VOLUME_METHOD__', method(prefs, 'public static function toggleVolumeKeys'))
    files['import.hx'] = '#if !macro\n' + files['import.hx'] + '\nimport states.TitleState;\n#end\n'
    files['serein/ui/MobileLayout.hx'] = (ROOT/'shared/serein/ui/MobileLayout.hx').read_text()
    for name in ('BitmapData', 'Shape'):
        files[f'openfl/display/{name}.hx'] = f'package openfl.display;class {name} {{}}'
    files['openfl/geom/Matrix.hx'] = 'package openfl.geom;class Matrix {}'
    files['flixel/graphics/FlxGraphic.hx'] = 'package flixel.graphics;class FlxGraphic {}'
    for name in ('TouchPad', 'Hitbox'):
        text = (source / f'mobile/objects/{name}.hx').read_text()
        start = text.index('public function new(')
        end = balanced(text, start)
        graphics = '''
 public static var graphicLoads=0;
 function createButton(x:Float,y:Float,g:String,c:Int,?ids:Array<MobileInputID>):TouchButton {graphicLoads++;return new TouchButton(x,y,ids);}
 function setExtrasPos():Void {}
''' if name == 'TouchPad' else '''
 public static var graphicLoads=0;
 function refresh():Void { for(i in 0...4) { add(new TouchButton()); graphicLoads++; } }
 function createHint(x:Float,y:Float,w:Int,h:Int,c:Int):TouchButton {graphicLoads++;return new TouchButton(x,y);}
 function applyInfinityDisplayOffset():Void {}
'''
        files[f'mobile/objects/{name}.hx'] = text[:end] + graphics + '\n}\n'
    for name in ('BaseMusicBeatState', 'BaseMusicBeatSubstate'):
        text = (source / f'backend/{name}.hx').read_text()
        methods = '\n'.join(method(text, f'public function {m}(') for m in ('addTouchPad', 'removeTouchPad', 'addTouchPadCamera', 'addMobileControls', 'removeMobileControls'))
        files[f'backend/{name}.hx'] = f'''package backend;class {name} extends FixtureState {{
public var touchPad:TouchPad;public var touchPadCam:FlxCamera;public var mobileControls:IMobileControls;public var mobileControlsCam:FlxCamera;
{methods}
}}'''
    options = (source / 'options/OptionsState.hx').read_text()
    start = options.index('var options:Array<String> = [')
    option_field = options[start:balanced(options, start, '[', ']')] + ';'
    dashboard = (source / 'states/SereinOptionsState.hx').read_text()
    start = dashboard.index('pages = [')
    pages = dashboard[start:balanced(dashboard, start, '[', ']')] + ';'
    play = (source / 'states/PlayState.hx').read_text()
    start = play.index('public function endSong()')
    cleanup = play[start:play.index('//Should kill you', start)] + '\nreturn true;\n}'
    title = (source / 'states/TitleState.hx').read_text()
    codename = (source / 'states/SereinCodenameState.hx').read_text()
    for marker, value in {
        '__END_METHOD__': cleanup, '__OPTIONS_FIELD__': option_field, '__DASHBOARD_PAGES__': pages,
        '__SKIN_CHOICES__': method(dashboard, 'function skinChoices('),
        '__TITLE_POINTER__': method(title, 'function handlePointer('),
        '__CODENAME_REFRESH__': method(codename, 'function refresh('),
        '__CODENAME_POINTER__': method(codename, 'function pointer('),
    }.items():
        files['Probes.hx'] = files['Probes.hx'].replace(marker, value)
    files['PlatformGateRegression.hx'] = HARNESS
    for name, text in files.items():
        path = dest / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    for name in ('backend/Controls.hx', 'mobile/input/MobileInputID.hx', 'mobile/objects/IMobileControls.hx'):
        shutil.copy2(source / name, dest / name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='serein-platform-gates-') as directory:
        dest = Path(directory)
        generate(dest)
        for target, defines in [('desktop', ['desktop']), ('Android', ['mobile', 'android'])]:
            command = [args.haxe, '-cp', str(ROOT/'shared'), '-cp', str(dest), '-D', 'MODS_ALLOWED', '-D', 'MODCHARTS_NOTITG_ALLOWED', '-D', 'TRANSLATIONS_ALLOWED']
            for define in defines:
                command += ['-D', define]
            print('PROFILE: ' + target, flush=True)
            subprocess.run(command + ['--run', 'PlatformGateRegression'], cwd=dest, check=True, timeout=30)


if __name__ == '__main__':
    main()

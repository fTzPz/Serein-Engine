#!/usr/bin/env python3
"""Exercise real INI/asset resolution and redirects, including Flixel's NextState.

The signal, screen and game objects are doubles; the factory type and adapter are
production code. This does not claim to render a mod on Windows or Android.
"""
from pathlib import Path
import shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
FILES={
 'import.hx':'import flixel.FlxG;import sys.io.File;import sys.FileSystem;using StringTools;',
 'flixel/FlxState.hx':'package flixel;class FlxState {public function new() {} }',
 'flixel/FlxGame.hx':'''package flixel;class FlxGame {
 public var _nextState:flixel.util.typeLimit.NextState;public function new() {} }''',
 'flixel/FlxG.hx':'''package flixel;class Signal {
 public var callbacks:Array<Void->Void>=[];public function new() {}
 public function add(fn:Void->Void):Void callbacks.push(fn);public function dispatch():Void for(fn in callbacks) fn();
 } class FlxG {public static var game=new FlxGame();public static var signals={preStateSwitch:new Signal()};}''',
 'backend/codename/CodenameCompat.hx':'package backend.codename;class CodenameCompat {public static var active=true;}',
 'backend/codename/CodenameModState.hx':'''package backend.codename;class CodenameModState extends flixel.FlxState {
 public var scriptName:String;public function new(name:String) {super();scriptName=name;} }''',
 'MainMenuState.hx':'class MainMenuState extends flixel.FlxState {public function new() super();}',
 'mod/data/config/modpack.ini':'''[Common]
NAME="Jeffy's Infinite Irida: The Shucks Demo!" # native mod metadata
API_VERSION=1
[Flags]
VERSION_MESSAGE="JII: # Shucks; = Demo"
[StateRedirects]
TitleState="irida/warning"
MainMenuState="irida/maindemo"
StoryMenuState="irida/maindemo"
FreeplayState="irida/maindemo"
''',
 'mod/data/states/irida/warning.hx':'function create() {}',
 'mod/data/states/irida/maindemo.HXC':'function create() {}',
 'low/data/config/modpack.ini':'[Common]\nNAME="Lower library"\nAPI_VERSION=0\n[StateRedirects]\nMainMenuState="wrong"',
 'force/data/config/flags.ini':'[StateRedirects.force]\nFreeplayState="irida/warning"',
 'ConfigTests.hx':r'''import backend.codename.CodenameModConfig as C;
import backend.codename.CodenameModAssets as A;
import backend.codename.CodenameStateRouting as R;
import backend.codename.CodenameModState as State;
class ConfigTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function main():Void {
  var root=Sys.args()[0];A.mount(root+'/mod');
  C.current=C.read([root+'/mod',root+'/low',root+'/force']);
  check(C.current.name=="Jeffy's Infinite Irida: The Shucks Demo!",'native mod name and high library priority');
  check(C.current.apiVersion==1,'API version keeps higher library priority');
  check(C.current.flags.get('VERSION_MESSAGE')=='JII: # Shucks; = Demo','quoted comments and equals preserved');
  check(C.current.redirects.get('MainMenuState')=='irida/maindemo','regular redirect priority');
  check(C.current.redirects.get('FreeplayState')=='irida/warning','native forced redirects');
  var start:State=cast R.startup();check(start.scriptName=='irida/warning','native warning screen starts the mod');
  var main:State=cast R.redirect(new MainMenuState());check(main.scriptName=='irida/maindemo','native menu uses case-insensitive script resolver');
  check(R.redirect(main)==main,'custom screens do not redirect a second time');
  R.init();R.init();check(FlxG.signals.preStateSwitch.callbacks.length==1,'one lifetime hook');
  var made=0;FlxG.game._nextState=()->{made++;return new MainMenuState();};
  FlxG.signals.preStateSwitch.dispatch();check(made==0,'factory construction stays after old-state destruction');
  var actual:State=cast FlxG.game._nextState.createInstance();
  check(made==1 && actual.scriptName=='irida/maindemo','real NextState factory reaches mod menu before built-in create');
  backend.codename.CodenameCompat.active=false;
  var plain=new MainMenuState();check(R.redirect(plain)==plain,'normal J-slice screen unaffected outside mod');
  backend.codename.CodenameCompat.active=true;
  C.current.redirects.set('TitleState','../outside');
  var failed=false;try R.startup() catch(e:Dynamic) failed=true;check(failed,'invalid redirect paths reported');
  C.current.redirects.set('TitleState','MainMenuState');C.current.redirects.set('MainMenuState','TitleState');
  failed=false;try R.startup() catch(e:Dynamic) failed=true;check(failed,'circular redirects reported');
  C.current=new C();check(R.startup()==null && R.redirect(plain)==plain,'plain song packs retain song-browser route');
  Sys.println('PASS: '+checks+' native Codename mod config and state routing checks');
 }
}'''
}
if __name__=='__main__':
 with tempfile.TemporaryDirectory(prefix='codename-mod-config-') as tmp:
  dest=Path(tmp)
  for name,value in FILES.items():
   path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(value)
  package=dest/'backend/codename'
  for name in ['CodenameModConfig','CodenameStateRouting','CodenameModAssets','CodenameModLayout','CodenameData']:
   shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',package)
  path=dest/'flixel/util/typeLimit';path.mkdir(parents=True)
  shutil.copy2(ROOT/'.haxelib/flixel/pinned/flixel/util/typeLimit/NextState.hx',path)
  subprocess.run(['haxe','-cp',str(dest),'--run','ConfigTests',str(dest)],cwd=dest,check=True)

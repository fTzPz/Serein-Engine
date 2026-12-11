#!/usr/bin/env python3
"""Exercise the real parser/native API and Flixel input group without a display."""
from pathlib import Path
import argparse
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]

IMPORT_TEST=r'''
import backend.codename.CodenameScriptSource;
import funkin.backend.utils.NativeAPI;
import funkin.backend.utils.FileAttributeWrapper;
import hscript.Parser;
import hscript.Interp;

class PlatformTests {
 static var count=0;
 static function check(value:Bool,message:String):Void {
  if(!value) throw message;
  count++;
 }
 static function parser(android:Bool):Parser {
  var p=new Parser();p.allowTypes=p.allowMetadata=p.allowJSON=p.allowRegex=true;
  p.preprocessorValues=['android'=>android,'mobile'=>android,'windows'=>!android,'desktop'=>!android,
   'linux'=>false,'cpp'=>true,'sys'=>true,'CODENAME_ENGINE'=>true,'CODENAME_ADAPTER'=>true,
   'PSYCH_ENGINE'=>true,'MOD_SUPPORT'=>true,'MODS_ALLOWED'=>true,'VIDEOS_ALLOWED'=>true];
  return p;
 }
 static function main():Void {
  var unused="import funkin.backend.utils.NativeAPI;\n// NativeAPI comment\nvar text='NativeAPI';\nvar value=7;";
  var clean=CodenameScriptSource.removeUnusedNativeImports(unused);
  check(!StringTools.startsWith(clean,"import"),"unused NativeAPI import removed");
  check(clean.split('\n').length==unused.split('\n').length,"line numbers preserved");
  var used="import funkin.backend.utils.NativeAPI;\nvar attr=NativeAPI.getFileAttributesRaw('file');";
  check(CodenameScriptSource.removeUnusedNativeImports(used)==used,"used NativeAPI preserved");
  var alias="import funkin.backend.utils.NativeAPI as Platform;\nvar result=Platform.getFileAttributesRaw('file');";
  check(CodenameScriptSource.removeUnusedNativeImports(alias)==alias,"used alias preserved");
  var interpolation="import funkin.backend.utils.NativeAPI as Platform;\nvar text='${Platform.getFileAttributesRaw(\"file\")}';";
  check(CodenameScriptSource.removeUnusedNativeImports(interpolation)==interpolation,"usage inside Haxe string interpolation retained");
  var annotated="import funkin.backend.utils.NativeAPI;\nvar platform:NativeAPI;";
  check(CodenameScriptSource.removeUnusedNativeImports(annotated)==annotated,"type usage preserved");
  var frame="import funkin.backend.system.framerate.Framerate;\nvar value=Framerate.debugMode;";
  check(CodenameScriptSource.removeUnusedNativeImports(frame)==frame,"used Framerate preserved");
  var window="import funkin.backend.utils.WindowUtils;\nvar value=3;";
  check(CodenameScriptSource.removeUnusedNativeImports(window).indexOf('import')<0,"unused WindowUtils removed");
  var usedWindow="import funkin.backend.utils.WindowUtils;\nWindowUtils.center();";
  check(CodenameScriptSource.removeUnusedNativeImports(usedWindow)==usedWindow,"used WindowUtils retained");
  var unknown="import missing.RequiredClass;\nvar value=1;";
  check(CodenameScriptSource.removeUnusedNativeImports(unknown)==unknown,"unrelated imports not discarded");
  for(android in [false,true]) {
   var i=new Interp();i.variables.set("NativeAPI",NativeAPI);
   i.execute(parser(android).parseString(clean));
   check(i.variables.get("value")==7,"unused import executes on platform");
   i.execute(parser(android).parseString(alias));
   check(i.variables.get("result")==-1,"real portable native implementation");
   i.execute(parser(android).parseString("import funkin.backend.utils.FileAttributeWrapper;var flags=new FileAttributeWrapper(0);var value=flags.getValue();"));
   check(i.variables.get("value")==0,"real FileAttributeWrapper import");
   var failed=false;try i.execute(parser(android).parseString(unknown)) catch(e:Dynamic) failed=true;
   check(failed,"unknown required imports still report errors");
  }
  check(NativeAPI.consoleColorToANSI(cast 12)==91,"original console color conversion");
  var files=Sys.args();
  var parsed=0;
  for(file in files) for(android in [false,true]) {
   var source=CodenameScriptSource.read(file);
   parser(android).parseString(source.code+'\n',source.origin);
   parsed++;
   if(StringTools.endsWith(file,'data/global.hx')) {
    if(file.indexOf('Collection')>=0) check(source.code.indexOf('import funkin.backend.utils.NativeAPI;')<0,"actual Collection unused import removed");
    if(file.indexOf('Hotfix')>=0) check(source.code.indexOf('import funkin.backend.system.framerate.Framerate;')>=0,"actual Hotfix required Framerate retained");
   }
  }
  Sys.println("PASS: "+count+" native/import checks; "+parsed+" real mod scripts parsed for Windows/Android");
 }
}
'''

TOUCH=r'''
package mobile.objects;
import flixel.FlxSprite;
import mobile.input.MobileInputID;

class TouchButton extends FlxSprite {
 public var IDs:Array<MobileInputID>;
 public var requested:Bool=false;
 public var pressed:Bool=false;
 public var justPressed:Bool=false;
 public var justReleased:Bool=false;
 public var released:Bool=true;
 public var polls:Int=0;
 public function new(ids:Array<MobileInputID>) {super();IDs=ids;}
 override public function update(elapsed:Float):Void {
  polls++;
  justPressed=requested && !pressed;
  justReleased=!requested && pressed;
  pressed=requested;released=!pressed;
 }
}
'''

TOUCH_TEST=r'''
import mobile.input.MobileInputManager;
import mobile.input.MobileInputID;
import mobile.objects.TouchButton;

class TouchTests {
 static var count=0;
 static function check(value:Bool,message:String):Void {
  if(!value) throw message;
  count++;
 }
 static function main():Void {
  var old=new MobileInputManager();
  var disabled=new TouchButton([NOTE_LEFT]);old.add(disabled);
  old.active=false;
  check(!disabled.active,"old scheduling disables children in real Flixel");
  disabled.requested=true;old.updateInput(0.016);
  check(!disabled.pressed,"old bug reproduces");
  var group=new MobileInputManager();group.manualInputUpdate=true;
  var left=new TouchButton([NOTE_LEFT,HITBOX_LEFT]),right=new TouchButton([NOTE_RIGHT,HITBOX_RIGHT]);
  group.add(left);group.add(right);group.updateTrackedButtons();
  check(left.active && right.active,"children remain active");
  left.requested=right.requested=true;
  group.updateInput(0.016);
  check(group.buttonJustPressed(NOTE_LEFT) && group.buttonJustPressed(NOTE_RIGHT),"simultaneous lane presses");
  check(group.buttonPressed(HITBOX_LEFT) && group.buttonPressed(HITBOX_RIGHT),"both original hitbox aliases");
  group.update(0.016);
  check(left.polls==1 && right.polls==1,"state update does not poll a second time");
  check(group.buttonJustPressed(NOTE_LEFT),"press edge remains until gameplay polls");
  group.updateInput(0.016);
  check(group.buttonPressed(NOTE_LEFT) && !group.buttonJustPressed(NOTE_LEFT),"held touch does not repeat edge");
  left.requested=right.requested=false;group.updateInput(0.016);
  check(group.buttonJustReleased(NOTE_LEFT) && group.buttonJustReleased(NOTE_RIGHT),"release edges");
  group.update(0.016);
  check(group.buttonJustReleased(NOTE_LEFT),"release edge survives state update");
  group.updateInput(0.016);
  check(group.buttonReleased(NOTE_LEFT) && !group.buttonJustReleased(NOTE_LEFT),"release edge expires next frame");
  Sys.println("PASS: "+count+" real Flixel input scheduling checks");
 }
}
'''

def write(root,name,body):
    p=root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(body)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mods",nargs="*",type=Path)
    args=parser.parse_args()
    scripts=sorted(p.resolve() for mod in args.mods for p in mod.rglob("*") if p.suffix in (".hx",".hscript",".hxc",".hxs"))
    with tempfile.TemporaryDirectory(prefix="psych-platform-") as directory:
        root=Path(directory)
        for name in ("backend/codename/CodenameScriptSource.hx","funkin/backend/utils/NativeAPI.hx","funkin/backend/utils/FileAttributeWrapper.hx","funkin/backend/utils/native/Windows.hx","funkin/backend/utils/native/Mac.hx"):
            dest=root/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/"source"/name,dest)
        write(root,"PlatformTests.hx",IMPORT_TEST)
        subprocess.run(["haxe","-lib","lime","-lib","openfl","-lib","flixel","-cp",str(ROOT/"vendor/hscript-improved"),"-cp",str(root),"-D","hscriptPos","--run","PlatformTests",*[str(p) for p in scripts]],cwd=ROOT,check=True)
        write(root,"mobile/objects/TouchButton.hx",TOUCH)
        write(root,"TouchTests.hx",TOUCH_TEST)
        write(root,"import.hx","import mobile.objects.TouchButton;\n")
        for name in ("mobile/input/MobileInputManager.hx","mobile/input/MobileInputID.hx"):
            dest=root/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/"source"/name,dest)
        subprocess.run(["haxe","-lib","lime","-lib","openfl","-lib","flixel","-cp",str(root),"--run","TouchTests"],cwd=ROOT,check=True)

if __name__=="__main__":
    main()


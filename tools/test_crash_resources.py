#!/usr/bin/env python3
"""Execute WeekData and AssetFile regressions with a real Haxe interpreter.

Only filesystem/data behavior is covered. Display, loading and GPU behavior still
require a complete engine build and platform execution.
"""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FILES = {
    "import.hx": "import sys.FileSystem; import sys.io.File; import states.PlayState; using StringTools;\n",
    "lime/utils/Assets.hx": "package lime.utils; class Assets { public static function exists(key:String):Bool return openfl.utils.Assets.exists(key);public static function getText(key:String):String return openfl.utils.Assets.texts.get(key); }\n",
    "openfl/utils/Assets.hx": "package openfl.utils; class Assets { public static var texts:Map<String,String>=[]; public static function exists(key:String):Bool return texts.exists(key); }\n",
    "tjson/TJSON.hx": "package tjson; class TJSON { public static function parse(value:String):Dynamic return haxe.Json.parse(value); }\n",
    "backend/Paths.hx": "package backend; class Paths { public static function getInstalledCampaigns():Array<String> return [];public static function safeModIsDirectory(p:String):Bool return p!=null && sys.FileSystem.exists(p) && sys.FileSystem.isDirectory(p);public static function readDirectory(p:String):Array<String> return sys.FileSystem.readDirectory(p);public static function mods(key:String=''):String return 'mods/'+key; public static function getSharedPath(key:String=''):String return 'assets/shared/'+key; }\n",
    "backend/Mods.hx": "package backend; class Mods { public static var currentModDirectory:String=''; public static function parseList():{enabled:Array<String>} return {enabled:['fixture']}; }\n",
    "backend/CoolUtil.hx": "package backend; class CoolUtil { public static function coolTextFile(key:String):Array<String> { var text=FileSystem.exists(key) ? File.getContent(key) : openfl.utils.Assets.texts.get(key); return text==null ? [] : text.split('\\n').filter(line -> line.length>0); } }\n",
    "backend/Startup.hx": "package backend; class Startup { public static var messages:Array<String>=[]; public static function mark(message:String):Void messages.push(message); }\n",
    "states/PlayState.hx": "package states; class PlayState { public static var isStoryMode:Bool=false; public static var storyWeek:Int=0; }\n",
    "CrashResourceTests.hx": r'''import backend.AssetFile;
import backend.WeekData;
import backend.Startup;
import sys.FileSystem;
import sys.io.File;

@:access(backend.WeekData)
class CrashResourceTests {
 static var checks:Int=0;
 static function check(ok:Bool, message:String):Void { if (!ok) throw message; checks++; }
 static function put(path:String, text:String):Void { FileSystem.createDirectory(haxe.io.Path.directory(path)); File.saveContent(path,text); }
 static function main():Void {
  Sys.setCwd(Sys.args()[0]);
  var raw:Dynamic=haxe.Json.parse('{"songs":[null,[],{"wrong":true},[3],["Legacy",null],["Colored","bf",[300,"20",-10]],"NamedOnly"]}');
  var week=new WeekData(cast raw,'legacy');
  check(week.songs.length==3,'invalid rows excluded without losing valid songs');
  check(week.songs[0][1]=='face','missing legacy icon gets default');
  check(week.weekBefore=='','omitted prerequisite is empty');
  check(week.startUnlocked,'older week starts unlocked by default');
  check(week.difficulties=='','missing difficulties is a string');
  check(week.weekCharacters.length==3,'missing story character list is usable');
  check(haxe.Json.stringify(week.songs[1][2])=='[255,20,0]','color values are finite and bounded');
  check(new WeekData(cast {songs:null},'empty').songs.length==0,'empty week never invents sample songs');
  var hidden=new WeekData(cast {songs:[['Hidden']],hideFreeplay:true,startUnlocked:false,weekBefore:'real'},'hidden');
  check(hidden.hideFreeplay && !hidden.startUnlocked && hidden.weekBefore=='real','explicit flags and prerequisite preserved');

  put('mods/fixture/Images/Stage/Back.PNg','fixture');
  var path=AssetFile.find('mods/fixture','images/stage/back.png');
  check(path=='mods/fixture/Images/Stage/Back.PNg' && FileSystem.exists(path),'mixed-case Windows image resolves on case-sensitive filesystem');
  put('mods/fixture/Images/A.png','exact'); put('mods/fixture/Images/a.PNG','other');
  check(AssetFile.find('mods/fixture','Images/A.png')=='mods/fixture/Images/A.png','exact filename wins');
  check(AssetFile.find('mods/fixture','Images/A.PNG')==null,'ambiguous case-only files are not chosen arbitrarily');
  check(AssetFile.find('mods/fixture','../outside')==null,'path traversal is rejected');
  check(AssetFile.find('mods/fixture','images/missing.png')==null,'missing file remains missing');

  put('mods/fixture/Weeks/Legacy.JSON',haxe.Json.stringify({songs:[['Legacy']]}));
  put('mods/fixture/Weeks/broken.json','{bad-json');
  put('mods/fixture/Weeks/empty.json',haxe.Json.stringify({songs:[null,[]]}));
  check(WeekData.getWeekFile('mods/fixture/weeks/Legacy.json').songs.length==1,'week filename case resolves');
  check(WeekData.getWeekFile('mods/fixture/Weeks/broken.json')==null,'malformed JSON handled');
  check(WeekData.getWeekFile('mods/fixture/Weeks/empty.json')==null,'week without valid songs ignored');
  openfl.utils.Assets.texts.set('assets/shared/weeks/embedded.json',haxe.Json.stringify({songs:[['Embedded']]}));
  openfl.utils.Assets.texts.set('assets/shared/weeks/weekList.txt','embedded');
  check(WeekData.getWeekFile('assets/shared/weeks/embedded.json').songs[0][0]=='Embedded','packaged assets fallback works with mods enabled');
  WeekData.reloadWeekFiles(false);
  check(WeekData.weeksList.contains('embedded') && WeekData.weeksList.contains('Legacy'),'reload keeps embedded and imported weeks');
  check(!WeekData.weeksList.contains('broken') && !WeekData.weeksList.contains('empty'),'bad week does not abort or pollute menu');
  check(WeekData.weeksLoaded.get('Legacy').folder=='fixture','physical case resolution preserves mod directory');
  check(Startup.messages.length>0,'handled failures leave diagnostics');
  Sys.println('PASS: '+checks+' filesystem and week regressions');
 }
}
''',
}

FILES['backend/AssetLoader.hx']='package backend;class AssetLoader {public static function loadText(p:String):String return p!=null && sys.FileSystem.exists(p) ? sys.io.File.getContent(p) : lime.utils.Assets.getText(p);public static function exists(p:String,?t:openfl.utils.AssetType):Bool return p!=null && (sys.FileSystem.exists(p) || lime.utils.Assets.exists(p));}'
FILES['openfl/utils/AssetType.hx']="package openfl.utils;enum abstract AssetType(String) {var TEXT='TEXT';}"


def main():
    if shutil.which("haxe") is None:
        print("BLOCKED: Haxe is unavailable; regression execution was not performed.")
        return 2
    with tempfile.TemporaryDirectory(prefix="psych-crash-regression-") as directory:
        root = Path(directory)
        for name, content in FILES.items():
            target = root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(content)
        for name in ("AssetFile", "WeekData"):
            shutil.copy2(ROOT / "source/backend" / (name + ".hx"), root / "backend" / (name + ".hx"))
        fixture = root / "fixture"
        fixture.mkdir()
        subprocess.run(["haxe", "-cp", str(root), "-D", "MODS_ALLOWED", "--run", "CrashResourceTests", str(fixture)], check=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Execute both unchanged Shucks globals through the production script bridge.
Display/audio classes are doubles; renderer, video playback and device gameplay
are not verified by this test. Native imports are tested separately.
"""
from pathlib import Path
import argparse
import shutil
import subprocess
import tempfile
from test_codename_architecture import FILES as BASE

ROOT=Path(__file__).resolve().parents[1]
FILES={k:v for k,v in BASE.items() if not k.startswith("mod/") and k!="ArchitectureTests.hx"}
FILES["flixel/FlxG.hx"]=FILES["flixel/FlxG.hx"].replace("class FlxG {","""class FlxG {
 public static var game=new FlxGame();
 public static var save:Dynamic={data:{}};
 public static var keys:Dynamic={justPressed:{F3:false,F5:false}};
 public static var mouse:Dynamic={visible:true,useSystemCursor:true,load:function(value:Dynamic,scale:Float=1) {}};
 public static function resetState():Void {}
""")
FILES.update({
"flixel/FlxGame.hx":"""package flixel;
class FlxGame {public var filters:Array<Dynamic>=[];public var _requestedState:Dynamic;public function new() {}}
""",
"openfl/filters/ShaderFilter.hx":"""package openfl.filters;
class ShaderFilter {public var shader:Dynamic;public function new(shader:Dynamic) this.shader=shader;}
""",
"openfl/text/TextFormat.hx":"""package openfl.text;
class TextFormat {public var font:String;public var size:Int;public var color:Int;
 public function new(font:String,size:Int,color:Int) {this.font=font;this.size=size;this.color=color;}}
""",
"lime/graphics/Image.hx":"""package lime.graphics;
class Image {public static function fromBytes(bytes:Dynamic):Dynamic return bytes;}
""",
"funkin/backend/system/framerate/Framerate.hx":"""package funkin.backend.system.framerate;
class Framerate {
 public static var enabled=false;public static var debugMode=1;
 public static var fontName="default";public static var textFormat:Dynamic={font:"default"};
 public static var fpsCounter:Dynamic={fpsNum:{defaultTextFormat:null},fpsLabel:{defaultTextFormat:null}};
 public static var memoryCounter:Dynamic={memoryText:{defaultTextFormat:null},memoryPeakText:{defaultTextFormat:null}};
 public static var codenameBuildField:Dynamic={defaultTextFormat:null};
}
""",
"backend/codename/GlobalDoubles.hx":"""package backend.codename;
class GlobalDoubles {
 public static var window:Dynamic={title:"Psych",resizable:true,setIcon:function(image:Dynamic) {}};
}
class Shader {
 public var g:Float=0;public var threshold:Float=0;public var intensity:Float=0;
 public var name:String;public function new(name:String) this.name=name;
}
class Options {public static var streamedMusic=false;public static var streamedVocals=false;public static var downscroll=true;}
class Paths {
 public static function image(name:String):String return name;
 public static function font(name:String):String return name;
 public static function getFontName(path:String):String return path;
}
class Assets {
 public static function getBytes(path:Dynamic):Dynamic return path;
 public static function getBitmapData(path:Dynamic):Dynamic return path;
}
class UnusedDisplayType {}
""",
"states/TitleState.hx":"""package states;class TitleState extends backend.MusicBeatState {public function new() super();}""",
"states/MainMenuState.hx":"""package states;class MainMenuState extends backend.MusicBeatState {public function new() super();}""",
"states/FreeplayState.hx":"""package states;class FreeplayState extends backend.MusicBeatState {public function new() super();}""",
})
binding=FILES["backend/codename/CodenameBindings.hx"]
binding=binding.replace('"PlayState"=>PlayState,',"""'FlxG'=>FlxG,
 'window'=>GlobalDoubles.window,
 'Paths'=>GlobalDoubles.Paths,'Assets'=>GlobalDoubles.Assets,
 'Options'=>GlobalDoubles.Options,'CustomShader'=>GlobalDoubles.Shader,
 'NdllUtil'=>CodenameNdll,'Framerate'=>funkin.backend.system.framerate.Framerate,
 'ShaderFilter'=>openfl.filters.ShaderFilter,'TextFormat'=>openfl.text.TextFormat,
 'Image'=>lime.graphics.Image,'FileSystem'=>sys.FileSystem,
 'RatioScaleMode'=>GlobalDoubles.UnusedDisplayType,
 'FlxVideoSprite'=>GlobalDoubles.UnusedDisplayType,'Handle'=>GlobalDoubles.UnusedDisplayType,
 'TitleState'=>states.TitleState,'MainMenuState'=>states.MainMenuState,'FreeplayState'=>states.FreeplayState,
 "PlayState"=>PlayState,""")
FILES["backend/codename/CodenameBindings.hx"]=binding
FILES["GlobalTests.hx"]=r'''
import backend.codename.CodenameScripting as S;
import backend.codename.CodenameCompat as C;
import backend.codename.CodenameBindings as B;
import backend.codename.CodenameModAssets as A;
import backend.codename.GlobalDoubles as G;
import funkin.backend.system.framerate.Framerate as F;

class GlobalTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  for(root in Sys.args()) {
   B.errors=[];C.activeRoot=root;A.mount(root);FlxG.state=new backend.MusicBeatState();
   S.mount(root);
   check(S.globals.scripts.length==1,root+": actual global loaded");
   check(B.errors.length==0,root+": initialization has no errors: "+B.errors.join(";"));
   check(F.enabled,root+": counter enabled for mod lifetime");
   if(root.indexOf("Collection")>=0) {
    check(G.window.title=="The Shucks Collection","Collection window title");
    check(G.window.resizable==false,"Collection resize option");
    check(FlxG.mouse.visible && !FlxG.mouse.useSystemCursor,"Collection cursor settings");
    var script=S.globals.scripts[0];
    check(Reflect.isFunction(script.get("setWallpaper")) && Reflect.isFunction(script.get("getWallpaper")),"unused platform effects remain callable without eager loading");
    FlxG.game._requestedState=new states.TitleState();
    S.globals.call("preStateSwitch");
    check(Std.isOfType(FlxG.game._requestedState,backend.codename.CodenameModState),"Collection native state redirection");
    check(FlxG.game._requestedState.scriptName=="custom/title","Collection retains original custom menu");
    S.globals.call("postStateSwitch");
    check(G.window.title=="The Shucks Collection","Collection post-switch callback");
   } else {
    check(FlxG.save.data.iridaSeenIntro==false && FlxG.save.data.iridaCutscenes==true,"Hotfix save defaults");
    check(backend.codename.GlobalDoubles.Options.streamedMusic && backend.codename.GlobalDoubles.Options.streamedVocals,"Hotfix streaming settings");
    check(!backend.codename.GlobalDoubles.Options.downscroll,"Hotfix intended downscroll override");
    check(FlxG.game.filters.length==1,"Hotfix game shader added through real interpreter adapter");
    S.globals.call("update",[0.016]);
    check(F.debugMode==0,"Hotfix real FPS callback executes");
    S.globals.call("postStateSwitch");
    check(F.fpsCounter.fpsNum.defaultTextFormat.font=="SuperMario256.ttf","Hotfix FPS font callback");
    check(F.memoryCounter.memoryText.defaultTextFormat==F.codenameBuildField.defaultTextFormat,"Hotfix chained label fields");
   }
   check(B.errors.length==0,root+": callbacks have no errors: "+B.errors.join(";"));
   S.unmount();
   check(!F.enabled,root+": counter disabled after unmount");
   if(root.indexOf("Hotfix")>=0) {
    check(FlxG.game.filters.length==0,"Hotfix shader removed on destroy");
    check(F.fpsCounter.fpsNum.defaultTextFormat.font==F.fontName,"Hotfix FPS font restored");
   }
  }
  Sys.println("PASS: "+count+" actual Shucks global initialization/callback checks with display doubles");
 }
}
'''
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mods",nargs="+",type=Path)
    args=parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="psych-shucks-globals-") as directory:
        dest=Path(directory)
        for name,text in FILES.items():
            path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
        for name in ("CodenameScript","CodenameSpriteTools","CodenameScriptSource","CodenameScriptPack","CodenameScripting","CodenameModAssets","CodenameModLayout","CodenameModState","CodenameStage","CodenameData","CodenameNdll"):
            shutil.copy2(ROOT/"source/backend/codename"/(name+".hx"),dest/"backend/codename"/(name+".hx"))
        subprocess.run(["haxe","-cp",str(ROOT/"vendor/hscript-improved"),"-cp",str(dest),"-D","HSCRIPT_ALLOWED","-D","hscriptPos","--run","GlobalTests",*[str(p.resolve()) for p in args.mods]],cwd=dest,check=True)
if __name__=="__main__":
    main()


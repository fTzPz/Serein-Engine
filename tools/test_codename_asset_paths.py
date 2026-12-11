#!/usr/bin/env python3
"""Run native path calls against real layered files, without a display."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CODE = r'''
import backend.codename.CodenameAssetPaths as P;
import backend.codename.CodenameModAssets as A;
using StringTools;
class AssetPathTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function main():Void {
  A.mount("engine/mods/Dustin");
  var images=["png","jpg","jpeg"];
  check(P.get("images/DO_NOT_DELETE",null,"jpg",images).endsWith("DO_NOT_DELETE.JPG"),"Dustin's explicit JPEG and case-preserved path");
  check(P.get("images/DO_NOT_DELETE",null,["png","jpg"],images).endsWith("DO_NOT_DELETE.JPG"),"extension arrays locate JPEG");
  check(P.get("images/mixed",null,null,images).endsWith("mods/Dustin/images/mixed.jpg"),"mod JPEG overrides engine PNG");
  check(P.get("images/base",null,null,images).endsWith("engine/assets/images/base.png"),"engine base image inherited");
  check(P.get("assets/images/base",null,null,images).endsWith("engine/assets/images/base.png"),"assets prefix accepted");
  check(P.get("images/mixed","default",null,images).endsWith("engine/assets/images/mixed.png"),"named base library");
  check(P.get("images/photo.JPG",null,null,images).endsWith("photo.JPG"),"explicit image extension is not doubled");
  check(P.get("images/name.with.dots",null,null,images).endsWith("name.with.dots.png"),"dots in image keys preserved");
  check(P.get("sounds/bell",null,["ogg","wav"],["ogg"]).endsWith("bell.WAV"),"desktop and mobile WAV fallback");
  check(P.get("data/options.xml").endsWith("options.xml"),"raw text path keeps extension");
  var physical=P.get("images/DO_NOT_DELETE",null,"jpg",images);
  check(P.get(physical)==physical,"already resolved path preserved");
  check(P.get("images/missing",null,"jpg",images)=="images/missing.jpg","missing JPEG retains requested extension for fallback");
  var rejected=false;try P.get("../outside",null,null,images) catch(e:Dynamic) rejected=true;
  check(rejected,"unsafe mod traversal rejected");
  rejected=false;try P.get("images/key",null,"../png",images) catch(e:Dynamic) rejected=true;
  check(rejected,"invalid extension rejected");
  var parser=new hscript.Parser();parser.allowTypes=true;
  var interp=new hscript.Interp();interp.variables.set("nativePath",P.get);
  interp.execute(parser.parseString('var asset=nativePath("images/DO_NOT_DELETE",null,"jpg",["png"]);'));
  check(interp.variables.get("asset")==physical,"real HScript calls the native optional-argument signature");
  Sys.println("PASS: "+checks+" native Codename asset-path checks");
 }
}
'''
with tempfile.TemporaryDirectory(prefix="codename-paths-") as tmp:
    dest=Path(tmp)
    target=dest/"backend/codename"
    target.mkdir(parents=True)
    for name in ["CodenameAssetPaths", "CodenameModAssets", "CodenameModLayout", "CodenameData"]:
        shutil.copy2(ROOT/"source/backend/codename"/f"{name}.hx", target)
    (dest/"AssetPathTests.hx").write_text(CODE)
    for name in ["engine/mods/Dustin/images/DO_NOT_DELETE.JPG", "engine/mods/Dustin/images/mixed.jpg",
                 "engine/mods/Dustin/images/photo.JPG", "engine/mods/Dustin/images/name.with.dots.png",
                 "engine/mods/Dustin/sounds/bell.WAV", "engine/mods/Dustin/data/options.xml",
                 "engine/assets/images/mixed.png", "engine/assets/images/base.png"]:
        p=dest/name
        p.parent.mkdir(parents=True,exist_ok=True)
        p.write_text("asset")
    subprocess.run(["haxe","-cp",str(dest),"-cp",str(ROOT/"vendor/hscript-improved"),
                    "--run","AssetPathTests"],cwd=dest,check=True)

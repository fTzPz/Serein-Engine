#!/usr/bin/env python3
"""Run the actual Paths resolver methods against disk; no fake resolver.

Only OpenFL's packaged asset registry and Mods configuration are doubled. This
catches Android case-sensitive paths and the optional argument order regression.
"""
from pathlib import Path
import re, shutil, subprocess, tempfile
ROOT=Path(__file__).resolve().parents[1]

def methods(source, names=None):
    result=[]
    for name in (names or ['getPath','getFolderPath','getSharedPath','getTextFromFile','fileExists',
                          'modFolders','mods','normalizeModKey','addUniqueModsRoot','getModsRootDirectories',
                          'getModsSearchRoots','getCampaignsRoot','hasCampaign','getPrimaryModsRoot','safeModPathExists']):
        found=re.search(r'^[ \t]*(?:(?:inline|static|public)\s+)*function\s+'+name+r'\(',source,re.M)
        if not found: raise RuntimeError(name)
        start=found.start(); brace=source.find('{',found.end()); semi=source.find(';',found.end())
        if semi>=0 and semi<brace: end=semi+1
        else:
            level=1;end=brace+1
            while level:
                if source[end]=='{':level+=1
                elif source[end]=='}':level-=1
                end+=1
        result.append(source[start:end])
    return '\n'.join(result)

CODE=r'''
import backend.Paths as P;import backend.Mods as M;import sys.io.File;import sys.FileSystem as FS;
class PathTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok)throw message;count++;}
 static function main():Void {
  M.currentModDirectory='Active';
  check(P.getTextFromFile('images/atlas/Animation.json')=='active-animation','AnimateAtlas JSON uses mod root, not assets/true');
  check(P.getTextFromFile('custom_notetypes/Example.txt')=='note-config','custom note type config');
  check(P.getTextFromFile('images/atlas/Animation.json',true)=='base-animation','ignoreMods bypasses selected and global mods');
  check(P.getTextFromFile('only-global.txt')=='global','global mod fallback');
  check(P.getTextFromFile('loose.txt')=='loose','loose mods fallback');
  check(P.getTextFromFile('missing.txt')==null,'missing text stays null');
  check(P.getPath('Inst.ogg',TEXT,'songs')=='assets/songs/Inst.ogg','library argument still remains separate');
  check(P.getTextFromFile('IMAGES/MIXED/animation.JSON')=='case-animation','case-insensitive asset path on Android');
  check(P.fileExists('images/mixed/Animation.json',TEXT),'existence agrees with resolved asset');
  check(P.fileExists('TRACK/inst.OGG',TEXT,false,'songs'),'songs library existence resolves case');
  check(!P.fileExists('images/mixed/Animation.json',TEXT,true),'ignoreMods existence cannot see mods');
  check(P.getTextFromFile('ambiguous.txt')==null,'ambiguous case-fold path is not chosen arbitrarily');
  M.currentModDirectory='Missing';
  check(P.getTextFromFile('images/atlas/Animation.json')=='base-animation','base asset fallback');
  Sys.println('PASS: '+count+' production Paths filesystem checks');
 }
}'''

def main():
 with tempfile.TemporaryDirectory(prefix='jslice-paths-') as d:
  root=Path(d)
  fixture={'mods/Active/images/atlas/Animation.json':'active-animation',
   'assets/shared/images/atlas/Animation.json':'base-animation',
   'mods/Active/custom_notetypes/Example.txt':'note-config','mods/Global/only-global.txt':'global',
   'mods/loose.txt':'loose','mods/Active/images/Mixed/Animation.json':'case-animation',
   'mods/Active/Songs/Track/Inst.ogg':'audio','mods/Active/AMBIGUOUS.txt':'one','mods/Active/Ambiguous.TXT':'two'}
  for n,s in fixture.items():p=root/n;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(s)
  pkg=root/'backend';pkg.mkdir(exist_ok=True)
  (pkg/'Paths.hx').write_text('''package backend;import sys.FileSystem;import sys.io.File;import openfl.utils.AssetType;import openfl.utils.Assets as OpenFlAssets;using StringTools;
 class Paths {public static var currentLevel:String;\n'''+methods((ROOT/'source/backend/Paths.hx').read_text())+'\n}')
  shutil.copy2(ROOT/'source/backend/AssetFile.hx',pkg/'AssetFile.hx')
  shutil.copy2(ROOT/'source/backend/AssetResolver.hx',pkg/'AssetResolver.hx')
  (pkg/'AssetLoader.hx').write_text('package backend;class AssetLoader {public static function loadText(p:String):String return sys.FileSystem.exists(p) ? sys.io.File.getContent(p) : null;public static function exists(p:String,?t:openfl.utils.AssetType):Bool return sys.FileSystem.exists(p);}')
  files={'backend/Mods.hx':'''package backend;class Mods {public static var currentModDirectory='';public static function getGlobalMods():Array<String> return ['Global'];}''',
  'backend/codename/CodenameCompat.hx':'''package backend.codename;class CodenameCompat {public static var active=false;public static function assetPath(key:String):String return key;}''',
  'openfl/utils/AssetType.hx':'''package openfl.utils;enum abstract AssetType(String) {var TEXT='TEXT';}''',
  'openfl/utils/Assets.hx':'''package openfl.utils;class Assets {public static function exists(path:String,?type:AssetType):Bool return sys.FileSystem.exists(path);}''',
  'PathTests.hx':CODE}
  for n,s in files.items():p=root/n;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(s)
  subprocess.run(['haxe','-cp',str(root),'-cp',str(ROOT/'shared'),'--define','MODS_ALLOWED','--run','PathTests'],cwd=root,check=True)
if __name__=='__main__':main()

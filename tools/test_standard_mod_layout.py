#!/usr/bin/env python3
"""Run the production resolver against a real shared assets/mods installation."""
from pathlib import Path
import shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
FILES={
 'assets/songs/Base/charts/normal.json':'{}',
 'assets/images/inherited.txt':'base',
 'assets/images/override.txt':'base',
 'mods/Native/songs/New Song/charts/Hard.JSON':'{}',
 'mods/Native/images/override.txt':'mod',
 'mods/Native/fonts/custom.ttf':'font',
 'mods/Wrapped/assets/songs/Wrapper/charts/normal.json':'{}',
 'mods/Psych/data/psych/psych.json':'{}',
 'mods/Psych/songs/psych/Inst.ogg':'audio',
 'mods/AssetOnly/data/characters/extra.xml':'<character/>',
 'mods/Declared/mod.json':'{"engine":"Codename Engine","name":"Declared"}',
 'mods/Malformed/mod.json':'not JSON',
 'Source/keep.txt':'unrelated',
 'plugins/keep.txt':'unrelated',
 'codename_mods/OldPack/songs/Old/charts/normal.json':'{}',
 'codename_mods/Compatibility-Test/songs/Test/charts/normal.json':'{}',
}
HARNESS=r'''import backend.codename.CodenameModLayout as L;
import backend.codename.CodenameModAssets as A;
import backend.codename.CodenameModCatalog as C;
class StandardModTests {
 static var count=0;
 static function check(ok:Bool,text:String):Void {if(!ok) throw text;count++;}
 static function main():Void {
  var found=L.installedPacks('.');
  check(found.length==6,'only base, four native mods and existing legacy mod');
  for(name in ['assets','mods/Native','mods/Wrapped','mods/AssetOnly','mods/Declared','codename_mods/OldPack']) check(found.contains(name),'discover '+name);
  for(name in ['mods/Psych','mods/Malformed','Source','plugins','codename_mods/Compatibility-Test']) check(!found.contains(name),'exclude '+name);
  check(!L.isCodenamePack('mods/Psych'),'Psych audio and section charts do not select native loader');
  check(!L.isCodenamePack('mods/Malformed'),'bad metadata does not break discovery');
  check(L.baseAssets('./mods/Native')=='./assets','shared native mod inherits installed assets');
  check(C.songs('./assets').length==1,'base songs directly playable');
  var songs=C.songs('./mods/Native');
  check(songs.length==2,'base plus native mod songs');
  check(songs[1].folder=='New Song' && songs[1].difficulties[0]=='Hard','case and spaces retained');
  check(A.roots.length==0,'discovery does not execute or mount scripts');
  A.mount('./mods/Native');
  check(sys.io.File.getContent(A.find('images/override.txt'))=='mod','own resources override base');
  check(sys.io.File.getContent(A.find('images/inherited.txt'))=='base','missing resources inherit base');
  check(A.find('fonts/custom.ttf')=='./mods/Native/fonts/custom.ttf','native custom font resolved');
  A.clear();
  Sys.println('PASS: '+count+' production standard assets/mods checks');
 }
}'''
if __name__=='__main__':
 with tempfile.TemporaryDirectory(prefix='jslice-standard-mods-') as temp:
  dest=Path(temp)
  for name,data in FILES.items():
   p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(data)
  package=dest/'backend/codename';package.mkdir(parents=True)
  for name in ['CodenameData','CodenameModAssets','CodenameModLayout','CodenameModCatalog']:
   shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',package/f'{name}.hx')
  (dest/'StandardModTests.hx').write_text(HARNESS)
  subprocess.run(['haxe','-cp',str(dest),'-main','StandardModTests','--interp'],cwd=dest,check=True)

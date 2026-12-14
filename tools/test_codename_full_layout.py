#!/usr/bin/env python3
"""Exercise the production filesystem resolver against intact engine/mod trees."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FILES = {
    'codename_mods/Engine Folder/assets/songs/Base Song/charts/normal.json': '{}',
    'codename_mods/Engine Folder/assets/images/inherited.txt': 'base',
    'codename_mods/Engine Folder/assets/images/override.txt': 'base',
    'codename_mods/Engine Folder/assets/data/global/LIB_default.hx': '',
    'codename_mods/Engine Folder/mods/Leaf/images/override.txt': 'mod',
    'codename_mods/Engine Folder/mods/Leaf/songs/Mixed Song/charts/Hard.JSON': '{}',
    'codename_mods/Engine Folder/mods/Leaf/songs/Mixed Song/meta.json': '{"displayName":"Mixed Case","difficulties":["hard"]}',
    'codename_mods/Engine Folder/mods/Leaf/songs/Mixed Song/scripts/older.HSX': '',
    'codename_mods/Engine Folder/addons/[HIGH] Shared/images/priority.txt': 'engine addon',
    'codename_mods/Engine Folder/mods/Leaf/addons/[HIGH] Shared/assets/images/priority.txt': 'local addon',
    'codename_mods/Engine Folder/mods/Leaf/addons/[LOW] Fallback/images/inherited.txt': 'low',
    'codename_mods/Engine Folder/mods/Leaf/addons/[LOW] Fallback/images/only-low.txt': 'low',
    'codename_mods/Direct Mod/songs/Direct/charts/normal.json': '{}',
    'codename_mods/Wrapped Mod/assets/songs/Wrapped/charts/normal.json': '{}',
    'direct_engine/assets/songs/Base/charts/normal.json': '{}',
    'direct_engine/mods/Direct Leaf/images/check.txt': 'direct',
    'direct_engine/plugins/unused.txt': '',
    'install/mods/Full Engine/assets/images/base.txt': 'base',
    'install/mods/Full Engine/mods/Native Child/songs/Song/charts/normal.json': '{}',
    'install/mods/Script Only/data/global.hx': '',
    'install/mods/Psych Only/data/song/song.json': '{}',
    'install/mods/Mixed Case/SONGS/Example/CHARTS/Normal.JSON': '{}',
    'case_high/SONGS/MIXED SONG/CHARTS/Hard.JSON': 'high',
    'case_low/songs/Mixed Song/charts/normal.json': 'low',
    'case_low/songs/Mixed Song/scripts/DoThing.HXC': '',
    'case_low/images/Ambig.txt': 'a',
    'case_low/images/AMBIG.TXT': 'b',
    'case_low/data/global/Effect.HX': '',
    'case_low/data/global/EFFECT.Hx': '',
}
HARNESS = r'''import backend.codename.CodenameModAssets as A;
import backend.codename.CodenameData as D;
import backend.codename.CodenameModLayout as L;
import backend.codename.CodenameModCatalog as C;
using StringTools;
class LayoutTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  var installed=L.installedPacks("install");
  check(installed.contains("mods/Full Engine/mods/Native Child"),"discover child mod even if base has no native chart");
  check(!installed.contains("mods/Full Engine"),"base assets alone do not become a playable pack");
  check(installed.contains("mods/Script Only"),"standalone Codename global script recognized");
  check(!installed.contains("mods/Psych Only"),"ordinary Psych chart is not misclassified");
  check(installed.contains("mods/Mixed Case"),"case-insensitive native chart discovery");
  var mixed=["case_high","case_low"];
  check(A.folders("songs",mixed).length==1,"overlay folders merge across case");
  check(A.files("songs/MIXED SONG/charts","json",mixed).length==2,"list charts across differently cased directory trees");
  check(A.find("songs/mixed song/charts/hard.json",mixed)=="case_high/SONGS/MIXED SONG/CHARTS/Hard.JSON","exact physical high-layer chart");
  check(A.script("SONGS/MIXED SONG/SCRIPTS/dothing",mixed)=="case_low/songs/Mixed Song/scripts/DoThing.HXC","script lookup resolves directory case");
  A.mount("case_low");
  check(A.scripts("SONGS/MIXED SONG/SCRIPTS").length==1,"script discovery resolves directory case");
  // Filesystems that fold case cannot contain two distinct names.
  if(sys.FileSystem.readDirectory("case_low/images").length==2) {
   check(A.find("images/ambig.txt")==null,"ambiguous folded filenames are rejected");
   check(A.find("images/Ambig.txt")!=null,"exact spelling wins");
  }
  if(sys.FileSystem.readDirectory("case_low/data/global").length==2) {
   check(A.script("data/global/effect")==null,"ambiguous folded script names are rejected");
   check(A.script("data/global/Effect.HX")!=null,"explicit exact script spelling wins");
  }
  A.clear();
  var root="codename_mods/Engine Folder/mods/Leaf";
  var packs=L.packs("codename_mods");
  check(packs.contains("Engine Folder"),"whole engine has a base entry");
  check(packs.contains("Engine Folder/mods/Leaf"),"native nested mod is discovered");
  check(packs.contains("Direct Mod") && packs.contains("Wrapped Mod"),"direct and assets-wrapped mods still discovered");
  check(L.assetRoot("codename_mods/Engine Folder")=="codename_mods/Engine Folder/assets","engine asset root");
  check(L.assetRoot(root)==root,"direct mod root");
  check(L.baseAssets(root)=="codename_mods/Engine Folder/assets","nested mod inherits engine base");
  check(L.baseAssets("codename_mods/Engine Folder")==null,"base assets not mounted twice");
  check(L.baseAssets("codename_mods/Direct Mod")==null,"standalone mod has no foreign base");
  A.mount(root);
  check(sys.io.File.getContent(A.find("images/override.txt"))=="mod","mod overrides inherited assets");
  check(sys.io.File.getContent(A.find("images/inherited.txt"))=="base","engine assets beat low addons");
  check(sys.io.File.getContent(A.find("assets/images/override.txt"))=="mod","native assets prefix resolves within active mod");
  check(sys.io.File.getContent(A.find("images/priority.txt"))=="local addon","local wrapped addon replaces shared engine addon");
  check(A.roots.filter(p->p.indexOf("[HIGH] Shared")>=0).length==1,"duplicate addon mounted once");
  check(sys.io.File.getContent(A.find("images/only-low.txt"))=="low","low addon fills missing resources");
  check(A.script("assets/songs/Mixed Song/scripts/older").endsWith("older.HSX"),"legacy HSX and exact physical case");
  check(A.scripts("assets/songs/Mixed Song/scripts").length==1,"HSX gameplay discovered once");
  check(A.files("assets/songs/Mixed Song/charts","json")[0].endsWith("Hard.JSON"),"chart extension case retained");
  check(L.libraryNames("codename_mods/Engine Folder/assets").contains("default"),"native default library global name");
  check(A.script("data/global/LIB_default")!=null,"inherited base LIB script is resolvable");
  var before=A.roots.copy(),songs=C.songs(root);
  check(songs.length==2,"menu includes inherited and mod songs");
  check(songs[1].folder=="Mixed Song" && songs[1].difficulties[0]=="Hard","menu retains chart path case");
  check(songs[1].name=="Mixed Case","display name from native meta");
  check(A.roots.join("|")==before.join("|"),"menu discovery does not remount the active mod");
  check(C.songs("codename_mods/Wrapped Mod").length==1,"wrapped mod catalog");
  var direct=L.packs("direct_engine");
  check(direct.length==2 && direct[0]=="assets" && direct[1]=="mods/Direct Leaf","assets and mods directly in section root");
  check(C.songs("direct_engine/mods/Direct Leaf").length==1,"direct-root mod inherits base songs");
  var rootStage=D.stage('<stage folder="/"><sprite name="sky" sprite="stages/example/sky"/></stage>');
  check(rootStage.objects[0].image=="stages/example/sky","slash stage folder selects the virtual image root");
  var nestedStage=D.stage('<stage folder="stages/example"><sprite name="sky" sprite="sky"/></stage>');
  check(nestedStage.objects[0].image=="stages/example/sky","relative stage folder still prefixes sprite paths");
  for (sprite in ["../outside", "/outside", "C:/outside"]) {
   var blocked=false;
   try D.stage('<stage folder="/"><sprite name="sky" sprite="'+sprite+'"/></stage>') catch(error:Dynamic) blocked=true;
   check(blocked,"rooted stage still rejects unsafe sprite key: "+sprite);
  }
  for(key in ["../outside","assets/../outside","assets//images", "assets/C:/outside"]) {
   var blocked=false;try A.find(key) catch(error:Dynamic) blocked=true;
   check(blocked,"invalid relative key rejected: "+key);
  }
  A.clear();check(A.roots.length==0,"unmount clears all inherited layers");
  Sys.println("PASS: "+count+" actual Codename native-layout checks");
 }
}'''

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='psych-codename-layout-') as temporary:
        dest = Path(temporary)
        for name, content in FILES.items():
            file = dest / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(content)
        package = dest / 'backend/codename'
        package.mkdir(parents=True)
        for name in ['CodenameData', 'CodenameModAssets', 'CodenameModLayout', 'CodenameModCatalog']:
            shutil.copy2(ROOT / 'source/backend/codename' / f'{name}.hx', package / f'{name}.hx')
        (dest / 'LayoutTests.hx').write_text(HARNESS)
        subprocess.run(['haxe', '-cp', str(dest), '-main', 'LayoutTests', '--interp'], cwd=dest, check=True)

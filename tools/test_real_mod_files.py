#!/usr/bin/env python3
"""Read intact user-supplied mods through production format and filesystem code.

Display/audio and the packaged asset registry are doubled. This is not a native
playthrough and intentionally does not execute arbitrary custom menu callbacks.
"""
from pathlib import Path
import shutil,subprocess,tempfile,sys
from test_mod_file_paths import methods
from test_crash_resources import FILES as WEEK
from test_pslice_song_paths import STUBS as SONG
ROOT=Path(__file__).resolve().parents[1]
HX=r'''import backend.Paths as P;import backend.Mods as M;import backend.WeekData as W;import backend.Song as S;
import backend.codename.CodenameData as D;import backend.codename.CodenameModAssets as A;import backend.codename.CodenameModCatalog as C;
import sys.io.File;import sys.FileSystem as FS;using StringTools;
class RealModFiles {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok)throw message;checks++;}
 static function walk(root:String,extension:String):Array<String> {
  if(!FS.exists(root))return [];var out=[];
  for(n in FS.readDirectory(root)){var p=root+'/'+n;if(FS.isDirectory(p))out=out.concat(walk(p,extension));else if(p.toLowerCase().endsWith(extension))out.push(p);}return out;
 }
 static function main():Void {
  var psy=Sys.args()[0],cn=Sys.args()[1];FS.createDirectory('mods');
  // Use a symlink supplied by the runner: files remain byte-identical to the archive.
  M.currentModDirectory='Frostbite';W.reloadWeekFiles(false);
  check(W.weeksList.contains('frostbiteReboot'),'real Psych week is discovered for Freeplay');
  var week=W.weeksLoaded.get('frostbiteReboot');check(week.folder=='Frostbite' && week.songs.length>0,'real Psych week retains its mod namespace');
  var psychCharts=0,nativeCharts=0,atlasFiles=0;
  for(file in walk(psy+'/data','.json')) if(!file.endsWith('/events.json')) {
   var folder=haxe.io.Path.withoutDirectory(haxe.io.Path.directory(file));
   var name=haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(file));
   var song=S.loadFromJson(name,folder);check(song.notes!=null && song.bpm>0,'actual Psych chart loads: '+name);
   check(FS.exists(P.getPath(''+folder+'/Inst.ogg',TEXT,'songs')),'actual Psych audio resolves');
   for(id in [song.player1,song.player2,song.gfVersion])if(id!=null && id!=''){
    var json=P.getTextFromFile('characters/'+id+'.json');
    // Base-game characters may be inherited from the stock release.
    check(json!=null,'actual Psych character JSON resolves '+id);
    var character:Dynamic=haxe.Json.parse(json);
    var image=P.getPath('images/'+character.image+'.png',TEXT);
    check(FS.exists(image),'actual Psych character image resolves '+character.image);
   }
   psychCharts++;
  }
  A.mount(cn);var catalog=C.songs(cn);check(catalog.length>0,'actual Codename Freeplay catalog is populated');
  for(entry in catalog)for(diff in entry.difficulties){
   var key='songs/'+entry.folder,raw:Dynamic=haxe.Json.parse(File.getContent(A.find(key+'/charts/'+diff+'.json')));
   var meta=D.mergeMeta(raw,haxe.Json.parse(File.getContent(A.find(key+'/meta.json'))));raw=D.legacyChart(raw,meta,entry.folder);
   for(ev in [key+'/events.json',key+'/charts/events.json']){var p=A.find(ev);if(p!=null)D.combineEvents(raw,haxe.Json.parse(File.getContent(p)));}
   check(D.issues(raw,meta).length==0,'actual Codename chart validation: '+entry.folder);
   var converted=D.convert(raw,meta,entry.folder),before=0,after=0;
   for(line in D.list(raw.strumLines))before+=D.list(line.notes).length;
   for(sec in D.list(converted.notes))after+=D.list(sec.sectionNotes).length;
   check(before==after && after>0,'all actual Codename notes preserved');
   check(A.find(key+'/song/Inst.ogg')!=null,'actual Codename instrumental resolves');
   for(line in D.list(raw.strumLines))for(id in D.list(line.characters)){
    var file=A.find('data/characters/'+id+'.xml');check(file!=null,'actual Codename character definition '+id);
    var c=D.character(File.getContent(file),id);
    check(A.find('images/'+c.image+'.png')!=null || A.find('images/'+c.image+'/Animation.json')!=null,'actual Codename character image '+id);
   }
   var stageFile=A.find('data/stages/'+converted.stage+'.xml');check(stageFile!=null,'actual stage XML resolves');
   for(o in D.list(D.stage(File.getContent(stageFile),raw).objects))if(o.type=='sprite'||o.type=='animatedSprite')
    check(A.find('images/'+o.image+'.png')!=null,'actual stage image resolves '+o.image);
   nativeCharts++;
  }
  // The same production getTextFromFile method used by AnimateAtlas reads every
  // original Hotfix animation/spritemap JSON, through its active Codename namespace.
  backend.codename.CodenameCompat.active=true;
  for(file in walk(cn+'/images','.json')){
   var key=file.substr(cn.length+1);var text=P.getTextFromFile(key);check(text!=null,'actual AnimateAtlas JSON loads '+key);haxe.Json.parse(new AtlasText()._removeBOM(text));atlasFiles++;
  }
  Sys.println('PASS: '+checks+' real mod resource/data checks; Psych charts='+psychCharts+', Codename charts='+nativeCharts+', atlas JSON='+atlasFiles);
 }
}'''
def main():
 psy,cn=[Path(p).resolve() for p in sys.argv[1:3]]
 with tempfile.TemporaryDirectory(prefix='jslice-real-mods-') as d:
  dest=Path(d);fixtures={**WEEK,**SONG};fixtures.pop('CrashResourceTests.hx',None)
  fixtures['import.hx']+='\nimport openfl.utils.AssetType;\n'
  fixtures['backend/Paths.hx']='''package backend;import sys.FileSystem;import sys.io.File;import openfl.utils.AssetType;import openfl.utils.Assets as OpenFlAssets;
class Paths {public static var currentLevel:String;\n'''+methods((ROOT/'source/backend/Paths.hx').read_text(),['getPath','getFolderPath','getSharedPath','getTextFromFile','fileExists','modFolders','mods','json','formatToSongPath'])+'\n}'
  fixtures['openfl/utils/AssetType.hx']="package openfl.utils;enum abstract AssetType(String) {var TEXT='TEXT';}"
  fixtures['openfl/utils/Assets.hx']="package openfl.utils;class Assets {public static var texts:Map<String,String>=[];public static function exists(p:String,?t:AssetType):Bool return sys.FileSystem.exists(p);}"
  fixtures['backend/Mods.hx']="package backend;class Mods {public static var currentModDirectory='Frostbite';public static function parseList():{enabled:Array<String>} return {enabled:['Frostbite']};public static function getGlobalMods():Array<String> return [];}"
  fixtures['states/PlayState.hx']=SONG['states/PlayState.hx'].replace('public static var SONG:', 'public static var isStoryMode=false;public static var storyWeek=0;public static var SONG:')
  fixtures['backend/codename/CodenameCompat.hx']=SONG['backend/codename/CodenameCompat.hx'].replace('public static var active:Bool=false;','public static var active:Bool=false;public static function assetPath(key:String):String {var p=CodenameModAssets.find(key);return p==null ? "assets/shared/"+key : p;}')
  fixtures['AtlasText.hx']='class AtlasText {public function new() {}'+methods((ROOT/'source/flxanimate/PsychFlxAnimate.hx').read_text(),['_removeBOM']).replace('function _removeBOM','public function _removeBOM')+'}'
  fixtures['RealModFiles.hx']=HX
  for n,s in fixtures.items():p=dest/n;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(s)
  for n in ['AssetFile','WeekData','Song','ChartNoteLane','PSliceSongPaths']:
   shutil.copy2(ROOT/'source/backend'/f'{n}.hx',dest/'backend'/f'{n}.hx')
  for n in ['CodenameData','CodenameModAssets','CodenameModLayout','CodenameModCatalog']:
   shutil.copy2(ROOT/'source/backend/codename'/f'{n}.hx',dest/'backend/codename'/f'{n}.hx')
  (dest/'mods').mkdir();(dest/'mods/Frostbite').symlink_to(psy,target_is_directory=True)
  # Base resources are inherited exactly as they are in the shipped engine.
  (dest/'assets').symlink_to(ROOT/'assets',target_is_directory=True)
  subprocess.run(['haxe','-cp',str(dest),'-D','MODS_ALLOWED','--run','RealModFiles',str(psy),str(cn)],cwd=dest,check=True)
if __name__=='__main__':main()

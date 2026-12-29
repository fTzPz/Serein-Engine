#!/usr/bin/env python3
"""Load real P-Slice Story/Freeplay charts with production Song/Difficulty code."""
from pathlib import Path
import shutil
import subprocess
import tempfile
from test_mod_file_paths import methods

ROOT = Path(__file__).resolve().parents[1]
STUBS = {
    'import.hx': '''import states.PlayState;
import backend.Paths;
import backend.StageData;
import backend.Mods;
import backend.Song;
import backend.WeekData;
import backend.Language;
import sys.FileSystem;
import sys.io.File;
using StringTools;
''',
    'backend/Paths.hx': '''package backend;
class Paths {
 public static function formatToSongPath(path:String):String {
  return ~/[.,'"%?!]/g.replace(~/[~&;:<>#\\s]/g.replace(path, '-'), '').trim().toLowerCase();
 }
 public static function json(key:String):String {
  var modPath=modFolders('data/'+key+'.json');
  if(sys.FileSystem.exists(modPath)) return modPath;
  for(prefix in ['assets/shared/data/','assets/base_game/shared/data/']) {
   var candidate=prefix+key+'.json';if(sys.FileSystem.exists(candidate)) return candidate;
  }
  return 'assets/shared/data/'+key+'.json';
 }
 public static function mods(key:String=''):String return Mods.fixtureRoot+'/'+key;
''' + methods((ROOT/'source/backend/Paths.hx').read_text(), ['modFolders']) + '\n}',
    'backend/Mods.hx': '''package backend;
class Mods {
 public static var currentModDirectory:String="";
 public static var fixtureRoot:String;
 public static var globalMods:Array<String> = [];
 public static function getGlobalMods():Array<String> return globalMods;
}''',
    'backend/Language.hx': 'package backend; class Language { public static function getPhrase(key:String, fallback:String):String return fallback; }',
    'backend/StageData.hx': 'package backend; class StageData { public static function loadDirectory(song:Dynamic):Void {} }',
    'backend/WeekData.hx': '''package backend;
class WeekData {
 public var folder:String; public var songs:Array<Dynamic>;public var difficulties:String;
 public function new(data:Dynamic,folder:String="") {this.folder=folder;songs=data.songs;difficulties=data.difficulties;}
 public static function getCurrentWeek():WeekData return null;
}''',
    'states/PlayState.hx': '''package states;
class PlayState {
 public static var SONG:backend.Song.SwagSong;
 public static var storyDifficulty:Int=1;
 public static var customAudioPath:String;
}''',
    'backend/Conductor.hx': 'package backend; typedef BPMChangeEvent = {var stepTime:Int;var songTime:Float;var bpm:Float;var ?stepCrochet:Float;} class Conductor {}',
    'backend/codename/CodenameCompat.hx': '''package backend.codename;
class CodenameCompat {
 public static var active:Bool=false;
 public static var sentinel:backend.Song.SwagSong;
 public static var packFolder='Test Pack';
 public static var songFolder='Test Song';
 public static var selectedChart:String;
 public static function reloadChart():backend.Song.SwagSong return sentinel;
 public static function assetPath(key:String):String return null;
 public static function openChart(pack:String, song:String, difficulty:String):backend.Song.SwagSong {
  selectedChart=pack+'/'+song+'/'+difficulty;
  return sentinel;
 }
}
''',
    'objects/Note.hx': "package objects; class Note { public static var defaultNoteTypes = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation']; }",
    'lime/utils/Assets.hx': '''package lime.utils;
class Assets {public static function exists(path:String):Bool return sys.FileSystem.exists(path);
public static function getText(path:String):String return sys.io.File.getContent(path);}
''',
}
HARNESS = r'''import backend.Song;
import backend.PSliceSongPaths;
import backend.Difficulty;
import backend.WeekData;
import backend.Paths;
import backend.Mods;
import backend.codename.CodenameCompat;
import haxe.io.Path;
import states.PlayState;
import sys.FileSystem;
import sys.io.File;
using StringTools;
class PSliceTests {
 static var checks=0;static var charts=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function writeChart(path:String, title:String):Void {
  FileSystem.createDirectory(Path.directory(path));
  File.saveContent(path,haxe.Json.stringify({song:title,format:'psych_v1'}));
 }
 static function inspect(song:String,diff:String):Void {
  var folder=Paths.formatToSongPath(song),suffix=Paths.formatToSongPath(diff)=='normal'?'':'-'+Paths.formatToSongPath(diff);
  var chart=Song.loadFromJson(folder+suffix,folder);charts++;
  check(chart!=null && chart.notes!=null,'chart loads: '+song+' '+diff);
  check(Math.isFinite(chart.bpm) && chart.bpm>0 && Math.isFinite(chart.speed) && chart.speed>0,'usable BPM/speed: '+song+' '+diff);
  var slug=Paths.formatToSongPath(chart.song);
  var audio=Mods.currentModDirectory==''?'assets/songs/'+slug:'example_mods/'+Mods.currentModDirectory+'/songs/'+slug;
  if(Mods.currentModDirectory=='' && !FileSystem.exists(audio+'/Inst.ogg')) audio='assets/base_game/songs/'+slug;
  check(FileSystem.exists(audio+'/Inst.ogg') && File.getBytes(audio+'/Inst.ogg').getString(0,4)=='OggS','real instrumental: '+song+' '+diff);
  if(chart.needsVoices) check(FileSystem.exists(audio+'/Voices.ogg') || FileSystem.exists(audio+'/Voices-Player.ogg'),'vocal stem: '+song+' '+diff);
  for(character in [chart.player1,chart.player2,chart.gfVersion]) if(character!=null && character!='')
   check(FileSystem.exists('assets/base_game/shared/characters/'+character+'.json') || FileSystem.exists('assets/shared/characters/'+character+'.json'),'character definition: '+character);
  check(chart.stage==null || chart.stage=='' || FileSystem.exists('assets/base_game/shared/stages/'+chart.stage+'.json')
   || FileSystem.exists('assets/shared/stages/'+chart.stage+'.json'),'authored stage definition: '+chart.stage);
 }
 static function main():Void {
  Mods.fixtureRoot=Path.join([Sys.args()[0],'mods']);
  var exists=function(key:String):Bool return key=='bopeebo-erect/bopeebo-erect-erect'||key=='bopeebo-erect/bopeebo-erect-nightmare';
  var path=PSliceSongPaths.resolve('bopeebo','bopeebo-erect',exists);
  check(path.folder=='bopeebo-erect' && path.chart=='bopeebo-erect-erect','native Erect folder');
  path=PSliceSongPaths.resolve('bopeebo','bopeebo-nightmare',exists);
  check(path.chart=='bopeebo-erect-nightmare','native Nightmare shares Erect folder');
  path=PSliceSongPaths.resolve('bopeebo','bopeebo-erect',function(key) return key=='bopeebo/bopeebo-erect' || exists(key));
  check(path.folder=='bopeebo','direct Psych chart wins');
  path=PSliceSongPaths.resolve('bopeebo','bopeebo-insane',exists);
  check(path.folder=='bopeebo' && path.chart=='bopeebo-insane','custom difficulty is not redirected');
  path=PSliceSongPaths.resolve('bopeebo','bopeebo',exists);
  check(path.chart=='bopeebo','missing normal chart is not silently replaced');
  path=PSliceSongPaths.resolve('fixture','fixture',function(key) return key=='fixture/fixture-normal');
  check(path.chart=='fixture-normal','Normal availability uses explicit -normal alias');
  path=PSliceSongPaths.resolve('fixture','fixture-normal',function(key) return key=='fixture/fixture');
  check(path.chart=='fixture','explicit Normal load may use suffix-free alias');
  path=PSliceSongPaths.resolve('fixture','fixture-normal',function(key) return key=='fixture/fixture' || key=='fixture/fixture-normal');
  check(path.chart=='fixture-normal','explicit direct Normal chart wins');
  var custom=PSliceSongPaths.available(['fixture'],[' Very Hard! '],function(key) return key=='fixture/fixture-very-hard');
  check(custom.length==1,'custom difficulty uses Paths filename normalization');
  Difficulty.loadFromWeek(new WeekData({songs:[],difficulties:' Easy , normal, ,Hard, NORMAL '},'ThirdParty'));
  check(Difficulty.list.join('|')=='Easy|normal|Hard','trim first difficulty and deduplicate canonical file names');
  Difficulty.list=['Previous custom'];
  Difficulty.loadFromWeek(new WeekData({songs:[],difficulties:' , , '},'ThirdParty'));
  check(Difficulty.list.join('|')=='Easy|Normal|Hard','empty declaration resets previous week difficulties');
  Difficulty.list=['Previous custom'];Difficulty.loadFromWeek(null);
  check(Difficulty.list.join('|')=='Easy|Normal|Hard','missing week safely resets default difficulties');
  Difficulty.loadFromWeek(new WeekData({songs:[['missing-chart-fixture']],difficulties:'Easy,Normal,Hard'}));
  check(Difficulty.list.length==0,'missing built-in charts cannot advertise a playable story difficulty');
  var weeks='assets/shared/weeks/';
  for(file in FileSystem.readDirectory(weeks)) if(file.endsWith('.json')) {
   var week=new WeekData(haxe.Json.parse(File.getContent(weeks+file)));
   Difficulty.loadFromWeek(week);
   var story=Difficulty.list.copy();check(story.length>0,'available story difficulty: '+file);
   for(entry in week.songs) {
    var name:String=entry[0];Difficulty.loadFromWeek(week,name);
    check(Difficulty.list.length>0,'available Freeplay difficulty: '+name);
    for(diff in Difficulty.list.copy()) inspect(name,diff);
    for(diff in story) inspect(name,diff);
   }
  }
  var raw=haxe.Json.parse(File.getContent(weeks+'week2.json'));
  var week=new WeekData(raw);Difficulty.loadFromWeek(week);
  check(!Difficulty.list.contains('Erect'),'story excludes a difficulty missing from one song');
  Difficulty.loadFromWeek(week,'South');check(Difficulty.list.contains('Erect'),'Freeplay keeps a song-specific Erect chart');
  Difficulty.loadFromWeek(week,'Monster');check(!Difficulty.list.contains('Erect'),'missing Freeplay Erect chart is not advertised');
  Difficulty.loadFromWeek(new WeekData(raw,'ThirdParty'));check(Difficulty.list.contains('Erect'),'third-party mod difficulty declarations are unchanged');
  var week1=new WeekData(haxe.Json.parse(File.getContent(weeks+'week1.json')));
  for(mode in ['Story','Freeplay']) {
   Difficulty.loadFromWeek(week1,mode=='Story'?null:'Bopeebo');
   for(remix in ['Erect','Nightmare']) {
    var remixIndex=Difficulty.list.indexOf(remix);
    var hardIndex=Difficulty.list.indexOf('Hard');
    check(remixIndex>=0 && hardIndex>=0,mode+' offers '+remix+' and Hard');
    var remixChart=Song.loadFromJson('bopeebo'+Difficulty.getFilePath(remixIndex),'bopeebo');
    check(remixChart!=null && Paths.formatToSongPath(remixChart.song)=='bopeebo-erect',mode+' remix chart title');
    var hardChart=Song.reloadDifficulty(hardIndex);
    check(hardChart!=null && Song.chartPath.endsWith('/bopeebo/bopeebo-hard.json'),mode+' can switch from '+remix+' to Hard');
    check(Song.reloadDifficulty(remixIndex)!=null && Song.chartPath.endsWith('/bopeebo-erect-'+remix.toLowerCase()+'.json'),mode+' can switch back to '+remix);
   }
  }
  Mods.currentModDirectory='MissingMod';
  // A selected Psych mod with a missing chart cannot borrow the built-in remix.
  var failed=false;try Song.getChart('bopeebo-erect','bopeebo') catch(e:Dynamic) failed=true;
  check(failed || Song.getChart('bopeebo-erect','bopeebo')==null,'mod chart remains in its own namespace');
  Mods.currentModDirectory='Legacy';
  Mods.globalMods=['Global'];
  var active=Mods.fixtureRoot+'/Legacy/data/senpai/';
  var global=Mods.fixtureRoot+'/Global/data/senpai/';
  writeChart(active+'senpai-normal.json','Active explicit Normal');
  check(Song.getChart('senpai','senpai').song=='Active explicit Normal','A mod chart with -normal overrides the bundled suffix-free chart');
  writeChart(global+'senpai.json','Global suffix-free Normal');
  check(Song.getChart('senpai','senpai').song=='Active explicit Normal','The active mod alias wins over a global mod direct match');
  writeChart(active+'senpai.json','Active suffix-free Normal');
  check(Song.getChart('senpai','senpai').song=='Active suffix-free Normal','The requested name wins within one mod');
  FileSystem.deleteFile(active+'senpai-normal.json');
  writeChart(global+'senpai-normal.json','Global explicit Normal');
  check(Song.getChart('senpai-normal','senpai').song=='Active suffix-free Normal','The active mod suffix-free chart wins for an explicit Normal request');
  writeChart(active+'events-normal.json','Wrong events file');
  check(Song.getChart('events','senpai')==null,'Normal alias lookup is excluded from external events');
  Mods.currentModDirectory='';
  Mods.globalMods=[];
  var stepManiaFolder=Sys.args()[0];
  PlayState.customAudioPath=stepManiaFolder;
  Song.loadedSongName='stepmania-fixture';
  Difficulty.list=['Beginner','Very Hard','Missing'];
  var hardFile=Path.join([stepManiaFolder,'very-hard.json']);
  File.copy('assets/shared/data/bopeebo/bopeebo-hard.json',hardFile);
  var stepManiaChart=Song.reloadDifficulty(1);
  check(stepManiaChart!=null && PlayState.SONG==stepManiaChart,'StepMania difficulty loads the external chart');
  check(Song.chartPath==hardFile && Song.loadedSongName=='stepmania-fixture','StepMania keeps the chart path and song key');
  check(PlayState.customAudioPath==stepManiaFolder,'StepMania retains its external audio directory');
  check(Song.reloadDifficulty(2)==null && PlayState.SONG==stepManiaChart && Song.chartPath==hardFile,'Missing StepMania chart preserves the running song');
  check(Song.reloadDifficulty(-1)==null,'A negative difficulty is rejected');
  check(Song.reloadDifficulty(Difficulty.list.length)==null,'An out-of-range difficulty is rejected');

  CodenameCompat.sentinel=cast {song:'Native Codename'};
  CodenameCompat.active=true;
  Difficulty.list=['Normal','Very Hard'];
  PlayState.storyDifficulty=0;
  check(Song.getChart('bopeebo-erect','bopeebo')==CodenameCompat.sentinel,'Codename chart handling remains separate');
  check(Song.reloadDifficulty(1)==CodenameCompat.sentinel,'Codename uses its own chart loader');
  check(CodenameCompat.selectedChart=='Test Pack/Test Song/Very Hard','Codename receives the new difficulty even while the old index is active');
  Sys.println('PASS: '+checks+' checks across '+charts+' built-in P-Slice chart loads');
 }
}'''

STUBS['backend/AssetLoader.hx']='''package backend;
class AssetLoader {
 public static function loadText(p:String):String return exists(p) ? lime.utils.Assets.getText(p) : null;
 public static function exists(p:String,?t:openfl.utils.AssetType):Bool return p!=null && lime.utils.Assets.exists(p);
}'''
STUBS['openfl/utils/AssetType.hx']="package openfl.utils;enum abstract AssetType(String) {var TEXT='TEXT';}"

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='psych-pslice-paths-') as temporary:
        dest = Path(temporary)
        for name, content in {**STUBS, 'PSliceTests.hx': HARNESS}.items():
            path = dest/name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content)
        for name in ['Song', 'Difficulty', 'PSliceSongPaths', 'ChartNoteLane', 'SongTiming', 'ChartCameraFocus', 'AssetFile']:
            shutil.copy2(ROOT/'source/backend'/f'{name}.hx', dest/'backend'/f'{name}.hx')
        subprocess.run(['haxe', '-cp', str(dest), '-cp', str(ROOT/'shared'), '-D', 'MODS_ALLOWED', '--run', 'PSliceTests', str(dest)], cwd=ROOT, check=True)

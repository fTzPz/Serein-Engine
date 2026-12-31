#!/usr/bin/env python3
"""Run production Haxe loaders/helpers with isolated graphics and asset adapters.

These are behavioral regressions, not an APK build or GPU shader compilation.
The temporary filesystem keeps chart-loading tests away from the real assets.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = [
    'backend/Song.hx', 'backend/WeekData.hx', 'backend/Highscore.hx', 'backend/PSliceSongPaths.hx',
    'backend/CoordinatePair.hx', 'backend/StageVisibility.hx', 'backend/MenuSelection.hx',
    'backend/HealthDrain.hx', 'backend/RuntimeShaderSource.hx', 'shaders/ErrorHandledShader.hx',
    'backend/codename/CodenameShaderSource.hx',
    'backend/SongTiming.hx', 'backend/ChartCameraFocus.hx', 'backend/ChartBackups.hx',
    'states/ErrorState.hx',
    'mobile/backend/MobileShader.hx', 'mobile/backend/GlslCompat.hx',
]
STUBS = {
    'import.hx': '''import states.PlayState;
import backend.Paths;
import backend.Mods;
import backend.StageData;
import backend.CoolUtil;
import backend.ClientPrefs;
import backend.Difficulty;
import backend.MusicBeatState;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import sys.FileSystem;
import sys.io.File;
import flixel.system.FlxAssets.FlxShader;
using StringTools;
''',
    'backend/Paths.hx': r'''package backend;
class Paths {
 public static var campaigns:Array<String>=[];
 public static function getInstalledCampaigns():Array<String> return campaigns;
 public static var currentLevel:String='week';
 public static function formatToSongPath(p:String):String
  return ~/[.,'"%?!]/g.replace(~/[~&;:<>#\s]/g.replace(p,'-'),'').trim().toLowerCase();
 public static function mods(p:String=''):String return 'mods/'+p;
 public static function modFolders(primary:String,?alias:String):String {
  var root=mods(Mods.currentModDirectory+'/');
  if (FileSystem.exists(root+primary)) return root+primary;
  return alias!=null && FileSystem.exists(root+alias) ? root+alias : root+primary;
 }
 public static function getSharedPath(p:String=''):String return 'assets/shared/'+p;
 public static function getFolderPath(p:String,folder:String):String return 'assets/'+folder+'/'+p;
 public static function json(p:String):String return getSharedPath('data/'+p+'.json');
 public static function safeModIsDirectory(p:String):Bool return FileSystem.exists(p) && FileSystem.isDirectory(p);
 public static function readDirectory(p:String):Array<String> return FileSystem.readDirectory(p);
 public static function image(p:String):String return p;
 public static function font(p:String):String return p;
}''',
    'backend/Mods.hx': '''package backend;
class Mods {
 public static var currentModDirectory:String='';
 public static var globals:Array<String>=['global-a','global-b'];
 public static function getGlobalMods():Array<String> return globals;
 public static function parseList():{enabled:Array<String>} return {enabled:['selected']};
}''',
    'backend/StageData.hx': 'package backend; class StageData { public static function loadDirectory(s:Dynamic):Void {} }',
    'backend/Startup.hx': 'package backend; class Startup { public static function mark(s:String):Void {} }',
    'backend/AssetFile.hx': 'package backend; class AssetFile { public static function find(root:String,key:String):String return null; }',
    'backend/AssetLoader.hx': '''package backend;
class AssetLoader {
 public static var bundled:Map<String,String>=[];
 public static function loadText(p:String):String {
  if(p==null) return null;
  if(bundled.exists(p)) return bundled.get(p);
  return FileSystem.exists(p) && !FileSystem.isDirectory(p) ? File.getContent(p) : null;
 }
 public static function exists(p:String,?type:openfl.utils.AssetType):Bool return loadText(p)!=null;
}''',
    'backend/CoolUtil.hx': '''package backend;
class CoolUtil { public static function coolTextFile(p:String):Array<String> {
 var text=AssetLoader.loadText(p);return text==null?[]:[for(line in text.split('\n')) if(line.trim()!='') line.trim()];
} }''',
    'backend/Difficulty.hx': '''package backend;
class Difficulty {
 public static var list=['Easy','Normal','Hard'];
 public static function getDefault():String return 'Normal';
 public static function getString(index:Int, translated:Bool):String return list[index];
 public static function getFilePath(index:Int):String return list[index].toLowerCase() == getDefault().toLowerCase() ? '' : '-' + list[index].toLowerCase();
}''',
    'backend/ClientPrefs.hx': 'package backend; class ClientPrefs { public static var data:Dynamic={mobileShaderPrecision:"Medium",antialiasing:true}; }',
    'backend/MusicBeatState.hx': '''package backend;
class MusicBeatState {
 public var controls={ACCEPT:false,BACK:false};
 public var touchPad:{buttonA:{justPressed:Bool},buttonB:{justPressed:Bool}}=null;
 public function new() {}
 public function create():Void {}
 public function update(elapsed:Float):Void {}
 public function add<T>(value:T):T return value;
 public function addTouchPad(d:String,a:String):Void touchPad={buttonA:{justPressed:false},buttonB:{justPressed:false}};
 public function addTouchPadCamera():Void {}
}''',
    'flixel/FlxG.hx': 'package flixel;class FlxG {public static var save={data:({}:Dynamic),flush:function():Void {}};public static var width=1280;public static var height=720;}',
    'flixel/FlxSprite.hx': '''package flixel;
class FlxSprite {
 public var color:Int;public var antialiasing:Bool;public var alpha:Float=1;
 public var scrollFactor:Dynamic={set:function():Void {}};
 public function new() {}
 public function loadGraphic(value:Dynamic):FlxSprite return this;
 public function screenCenter():Void {}
}''',
    'flixel/text/FlxText.hx': '''package flixel.text;
class FlxText extends flixel.FlxSprite {
 public var borderSize:Float;public var text:String;
 public function new(x:Float=0,y:Float=0,w:Float=0,text:String='',size:Int=16) {super();this.text=text;}
 public function setFormat(font:String,size:Int,color:Int,align:TextAlign,border:FlxTextBorderStyle,color2:Int):Void {}
}
enum abstract TextAlign(String) {var CENTER='center';}
enum abstract FlxTextBorderStyle(String) {var OUTLINE='outline';}
''',
    'flixel/util/FlxColor.hx': 'package flixel.util;class FlxColor {public static var WHITE=-1;public static var BLACK=0;public static var GRAY=0x888888;}',
    'backend/codename/CodenameCompat.hx': '''package backend.codename;
class CodenameCompat {
 public static var active:Bool=false;
 public static var packFolder:String;
 public static var songFolder:String;
 public static function openChart(pack:String,song:String,difficulty:String):backend.Song.SwagSong
  throw 'Codename chart lookup is disabled in this fixture';
 public static function reloadChart():backend.Song.SwagSong return null;
 public static function assetPath(key:String):String return 'codename/'+key;
}''',
    'states/PlayState.hx': '''package states;class PlayState {
 public static var SONG:backend.Song.SwagSong;public static var isStoryMode=false;public static var storyWeek=0;
 public static var customAudioPath:String;
}''',
    'objects/Note.hx': "package objects;class Note {public static var defaultNoteTypes=['','Alt Animation','Hey!','Hurt Note','GF Sing','No Animation'];}",
    'openfl/utils/AssetType.hx': "package openfl.utils;enum abstract AssetType(String) {var TEXT='TEXT';}",
    'lime/utils/Assets.hx': 'package lime.utils;class Assets {public static function exists(p:String):Bool return backend.AssetLoader.exists(p);}',
    'tjson/TJSON.hx': 'package tjson;class TJSON {public static function parse(s:String):Dynamic return haxe.Json.parse(s);}',
    'lime/graphics/opengl/GLProgram.hx': 'package lime.graphics.opengl;typedef GLProgram=Dynamic;',
    'lime/app/Application.hx': 'package lime.app;class Application {public static var current:Dynamic=null;}',
    'openfl/display/Shader.hx': '''package openfl.display;
class Shader {
 public var __data:Dynamic={};public var __glSourceDirty=false;
 public var data(get,never):Dynamic;function get_data():Dynamic {if(__data==null)__data={};return __data;}
 public function new() {} public function __init():Void {}
 function __updateGL():Void {}
 function __updateGLFromBuffer(buffer:openfl.display._internal.ShaderBuffer,offset:Int):Void {}
 public function __processGLData(source:String,storageType:String):Void {}
}''',
    # Rendering is outside this chart/event/failure-identity suite. Actual
    # camera bindings and ShaderBuffer uploads have their own pinned-class test.
    'openfl/display/_internal/ShaderBuffer.hx': 'package openfl.display._internal;class ShaderBuffer {}',
    'backend/RuntimeShaderCamera.hx': '''package backend;
class RuntimeShaderCamera {
 public static function update(shader:openfl.display.Shader):Void {}
 public static function restore(shader:openfl.display.Shader):Void {}
 public static function updateBuffer(shader:openfl.display.Shader,buffer:openfl.display._internal.ShaderBuffer):Void {}
}
interface RuntimeShaderCameraHost {public function getCameraUniformState():RuntimeShaderCameraState;}
class RuntimeShaderCameraState {public function new() {}}
''',
    'flixel/system/FlxAssets.hx': '''package flixel.system;
class FlxShader extends openfl.display.Shader {
 public static var vertex:String;public static var fragment:String;public static var fail:Bool=false;public static var compileCalls=0;
 public var glVertexSource:String;public var glFragmentSource:String;public var precisionHint:String='full';
 public function new() {super();}
 public function __createGLProgram(v:String,f:String):lime.graphics.opengl.GLProgram {
  compileCalls++;vertex=v;fragment=f;if(fail) throw 'simulated driver error';return {compiled:true};
 }
}''',
    'flixel/addons/display/FlxRuntimeShader.hx': '''package flixel.addons.display;
class FlxRuntimeShader extends flixel.system.FlxAssets.FlxShader {
 public function new(?fragment:String,?vertex:String) {super();glFragmentSource=fragment==null?'default fragment':fragment;glVertexSource=vertex==null?'default vertex':vertex;}
}''',
}

HARNESS = r'''import backend.Song;
import backend.WeekData;
import backend.Highscore;
import backend.PSliceSongPaths;
import backend.CoordinatePair;
import backend.StageVisibility;
import backend.MenuSelection;
import backend.RuntimeShaderSource;
import backend.AssetLoader;
import shaders.ErrorHandledShader;
import shaders.ErrorHandledShader.ErrorHandledRuntimeShader;
class ExposedRuntime extends ErrorHandledRuntimeShader {
 public function compile(v:String,f:String):Dynamic {
  // Match the production constructor's source-preparation step before the
  // driver hook; assigning raw GLES input here creates a different identity.
  glVertexSource=mobile.backend.MobileShader.source(v);glFragmentSource=mobile.backend.MobileShader.source(f);
  return __createGLProgram(glVertexSource,glFragmentSource);
 }
}
class ExposedBuiltin extends ErrorHandledShader {
 public function compile(v:String,f:String):Dynamic {glVertexSource=v;glFragmentSource=f;return __createGLProgram(v,f);}
}
class SereinRuntimeRegressions {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function write(path:String,value:String):Void {
  var dir=haxe.io.Path.directory(path);if(dir!='') FileSystem.createDirectory(dir);File.saveContent(path,value);
 }
 static function week(name:String,storyHidden:Bool,freeHidden:Bool):Void {
  var w:Dynamic=WeekData.createWeekFile();w.hideStoryMode=storyHidden;w.hideFreeplay=freeHidden;
  write('mods/selected/weeks/'+name+'.json',haxe.Json.stringify(w));
 }
 static function checkStoryDifficultySwitch():Void {
  var week=new WeekData(cast {
   songs:['first','second','third'],
   difficulties:'normal,erect,nightmare',
   storyName:'Imported Story',
   storySongVariants:{
    first:{erect:'first-erect',nightmare:'first-erect'},
    second:{erect:'second-erect',nightmare:'second-erect'},
    third:{erect:'third-erect',nightmare:'third-erect'}
   }
  },'imported');
  check(week.difficulties=='normal,erect,nightmare' && week.storyName=='Imported Story',
   'keep authored week text and difficulty declarations');
  var normal=week.storyPlaylist('normal');
  var erect=week.remainingStoryPlaylist(normal,'normal','erect');
  check(erect.join(',')=='first-erect,second-erect,third-erect','switch from Normal before the first song');
  erect.shift();
  var nightmare=week.remainingStoryPlaylist(erect,'erect','nightmare');
  check(nightmare.join(',')=='second-erect,third-erect','keep current position when variants share a folder');
  var remaining=week.remainingStoryPlaylist(nightmare,'nightmare','normal');
  check(remaining.join(',')=='second,third','restore normal folders without restarting the week');
  check(week.remainingStoryPlaylist(['custom-next'],'normal','erect')==null,'keep a playlist changed by a script');
  check(week.remainingStoryPlaylist([],'normal','erect')==null,'never restart a completed playlist');
  var legacy=new WeekData(cast {songs:['first','second','third']},'legacy');
  check(legacy.remainingStoryPlaylist(normal,'normal','erect')==null,'legacy weeks continue through their existing resolver');

  var original=Difficulty.list;
  Difficulty.list=['normal','erect','nightmare'];
  write('assets/shared/data/second/second.json','{"song":{"song":"Second","notes":[],"bpm":120}}');
  write('assets/shared/data/second-erect/second-erect-nightmare.json','{"song":{"song":"Second Nightmare","notes":[],"bpm":130}}');
  check(Song.loadFromJson('second','second')!=null,'start the second song in the base folder');
  check(Song.reloadDifficulty(2,nightmare[0])!=null && Song.loadedSongName=='second-erect',
   'reload the current chart from its selected variation folder');
  check(Song.reloadDifficulty(0,remaining[0])!=null && Song.loadedSongName=='second',
   'reload the original song and audio folder when returning to Normal');
  Difficulty.list=original;
 }
 static function main():Void {
  // Real loadFromJson used to overwrite compact legacy and v2 files on disk.
  var legacy='{"song":{"song":"legacy","notes":[{"sectionNotes":[[100,0,0],[150,-1,"Hey!","bf","1"]],"lengthInSteps":16,"mustHitSection":false}],"events":[[50,[["Screen Shake","0.1","0.2"]]]],"bpm":120,"speed":1,"player1":"bf","player2":"dad","player3":"gf","stage":"mainStageErect"}}';
  write('assets/shared/data/legacy/legacy.json',legacy);
  var s=Song.loadFromJson('legacy','legacy');
  check(s!=null && s.notes.length==1,'compact legacy chart loads');
  check(File.getContent('assets/shared/data/legacy/legacy.json')==legacy,'playing legacy chart preserves original bytes');
  check(s.notes[0].sectionNotes.length==1 && s.notes[0].sectionNotes[0][1]==4,'legacy lane converted once; event is not a note');
  check(s.events.length==2 && s.events[1][1][0][0]=='Hey!','legacy event retained beside existing event array');
  check(s.stage=='mainStageErect','native stage ID and offsets namespace preserved');
  var v2='{"format":"psych_v2","song":"modern","notes":[{"t":250,"d":5,"l":125}],"events":[{"t":500,"name":"Hey!","v":{"val1":"bf","val2":"1"}}],"characters":{"player":"bf","opponent":"dad","girlfriend":"gf"},"bpm":120,"stage":"schoolPico"}';
  write('assets/shared/data/modern/modern.json',v2);
  s=Song.loadFromJson('modern','modern');
  check(s!=null && s.notes[0].sectionNotes[0][1]==5,'v2 absolute note lane preserved');
  check(s.events[0][0]==500 && s.events[0][1][0][1]=='bf','v2 event timing and values preserved');
  check(File.getContent('assets/shared/data/modern/modern.json')==v2,'playing v2 chart preserves original bytes');
  write('assets/shared/data/broken/broken.json','{invalid');
  check(Song.getChart('broken','broken')==null,'parse failure returns null without stage dereference');
  s=Song.parseJSON('{"song":{"events":[[150,[["Hey!","bf","1"]]]]}}');
  check(s!=null && s.events.length==1 && s.notes.length==0,'events-only legacy JSON loads without notes');

  for(name in FileSystem.readDirectory('event-fixtures')) {
   var raw=File.getContent('event-fixtures/'+name);
   var data:Dynamic=haxe.Json.parse(raw);
   var expected:Array<Dynamic>=data.events==null ? data.song.events : data.events;
   var parsed=Song.parseJSON(raw,name);
   check(parsed!=null && parsed.events.length==expected.length,'event file row count '+name);
   for (i in 0...expected.length) {
    var row:Array<Dynamic>=expected[i], commands:Array<Dynamic>=[];
    for (j in 1...row.length) {
     var block:Array<Dynamic>=row[j];
     for (item in block) commands.push(item);
    }
    check(parsed.events[i][0]==row[0] && haxe.Json.stringify(parsed.events[i][1])==haxe.Json.stringify(commands),'timestamp, order and values '+name+' row '+i);
   }
  }
  var blocks = '{"format":"psych_v1","events":[[56727.2727272728,[["First",1,false]],[["Second","600","490"]],{"mod":1}],[56727.2727272728,[["Second","600","490"]]]]}';
  var rows=Song.parseJSON(blocks);
  check(rows!=null && rows.events.length==2 && rows.events[0][1].length==2,'multi-block event row keeps both blocks');
  check(rows.events[0][1][0][2]==false && rows.events[0][1][1][0]=='Second' && rows.events[0][2].mod==1,'same-time typed values and row metadata retained');
  var again=Song.parseJSON(haxe.Json.stringify(rows));
  check(again.events.length==2 && again.events[0][1].length==2 && again.events[1][1].length==1,'round trip preserves intentional duplicates');
  var cloned=serein.chart.ChartEvents.copyGroup(rows.events[0][1]);
  cloned[0][1]='changed';
  check(rows.events[0][1][0][1]==1,'editor command copy isolates field changes');
  check(Song.parseJSON('{"events":[[1,[["valid"]]],[2,[null]]]}')==null,'reject a broken import before replacing the old chart');
  check(Song.parseJSON('{"format":"psych_v1","events":[["oops",[["X"]]]]}')==null,'reject nonnumeric event time');
  check(Song.parseJSON('{"format":"psych_v1","events":[[1,[]]]}')==null,'reject empty command group');
  var typed=Song.parseJSON('{"format":"psych_v2","song":"typed","bpm":120,"events":[{"t":5,"name":"custom","v":{"target":2}},{"t":5,"name":"flag","v":false},{"t":5,"name":"pair","v":{"val1":7,"val2":true}}]}');
  check(typed.events[0][1].length==3 && haxe.Json.parse(typed.events[0][1][0][1]).target==2,'custom structured v2 value survives conversion');
  check(typed.events[0][1][1][1]=='false' && typed.events[0][1][2][1]=='7' && typed.events[0][1][2][2]=='true','scalar and paired v2 values');
  check(Math.isNaN(serein.chart.ChartEvents.decimal('1bad')) && serein.chart.ChartEvents.decimal(' -2.5e1 ')==-25,'strict decimal input');
  var tempoRows=Song.parseJSON('{"events":[[500,[["Change BPM",180,""]],[["Change BPM",240,""]]]]}');
  var points=backend.SongTiming.build(120,[{sectionBeats:4,mustHitSection:true,sectionNotes:[]},{sectionBeats:4,mustHitSection:false,sectionNotes:[],changeBPM:true,bpm:90}],tempoRows.events);
  check(backend.SongTiming.timeAtStep(points,16,120)==1250,'last same-time BPM wins until a section change');
  for(ms in [-25.0,0.0,500.0,695.125,1250.0,1749.75])
   check(Math.abs(backend.SongTiming.timeAtStep(points,backend.SongTiming.stepAt(points,ms,120),120)-ms)<0.000001,'editor round trip at '+ms);
  var oldRows = [0.0,16.0,32.0], newRows = [0.0,12.0,28.0];
  for(step in [-1.0,0.0,8.0,15.75,16.0,23.5,32.0,41.25]) {
   var mapped = backend.SongTiming.remapSectionStep(step,oldRows,newRows);
   check(Math.abs(backend.SongTiming.remapSectionStep(mapped,newRows,oldRows)-step)<0.000001,'section resize round trip '+step);
  }
  check(backend.SongTiming.remapSectionStep(8,oldRows,newRows)==6 && backend.SongTiming.remapSectionStep(18,oldRows,newRows)==14,'hold endpoints keep their local positions');
  check(backend.SongTiming.remapSectionStep(40,oldRows,[0.0,12.0])==36,'unmatched tail survives a shorter section table');
  check(Song.editorError(typed)==null && Song.editorError(rows)!=null,'only full charts can replace the editor song');
  check(Song.editorError(Song.parseJSON('{"format":"psych_v1","song":"x","bpm":120,"notes":[{"sectionNotes":[[1,2,"bad"]]}]}'))!=null,'invalid sustain rejected before opening');
  check(Song.editorError(Song.parseJSON('{"format":"psych_v1","song":"x","bpm":120,"notes":[{"sectionNotes":[],"changeBPM":true,"bpm":0}]}'))!=null,'invalid section BPM rejected before opening');
  check(backend.ChartBackups.list().length==0,'no backups on first use');
  var backupName = backend.ChartBackups.save(typed,null,0);
  check(backupName.endsWith('.bkp') && !backupName.endsWith('..bkp'),'single extension for new backups');
  var restored = Song.parseJSON(File.getContent('backups/'+backupName),'autosave',null);
  check(Song.editorError(restored)==null && Reflect.hasField(restored,'__original_path') && Reflect.field(restored,'__original_path')==null,'untitled autosave round trip');
  check(!Reflect.hasField(typed,'__original_path'),'backup never mutates editor data');
  var oldName='original_2020-01-01_00-00-00..bkp';
  FileSystem.rename('backups/'+backupName,'backups/'+oldName);
  check(backend.ChartBackups.list().indexOf(oldName)>=0,'old double extension still visible');
  write('backups/manual.bkp','unrelated');
  write('backups/noise_2020-01-01_00-00-00.bkp','{"notes":[]}');
  var newest = backend.ChartBackups.save(typed,'content://storage/123',1);
  check(FileSystem.exists('backups/'+newest) && FileSystem.exists('backups/'+oldName),'URI autosave preserves an untitled draft');
  var prior = backend.ChartBackups.save(typed,'charts/local.json',1);
  var other = backend.ChartBackups.save(typed,'charts/local-hard.json',1);
  var latest = backend.ChartBackups.save(typed,'charts/local.json',1);
  check(FileSystem.exists('backups/'+latest) && !FileSystem.exists('backups/'+prior),'rotate the same saved chart only');
  check(FileSystem.exists('backups/'+other) && FileSystem.exists('backups/'+newest),'retain the other difficulty and URI draft');
  check(File.getContent('backups/manual.bkp')=='unrelated' && FileSystem.exists('backups/noise_2020-01-01_00-00-00.bkp'),'unrelated files left untouched');
  var failedBackup=false;
  try { backend.ChartBackups.save(rows,null,1); } catch (_:Dynamic) { failedBackup=true; }
  check(failedBackup && FileSystem.exists('backups/'+newest),'invalid chart does not rotate last backup');

  var p=CoordinatePair.read([-125.5,0]);check(p[0]==-125.5 && p[1]==0,'authored negative/fractional/zero offset unchanged');
  p=CoordinatePair.read([17]);check(p[0]==17 && p[1]==0,'only missing offset component defaults');
  p=CoordinatePair.read([Math.NaN,Math.POSITIVE_INFINITY],3,4);check(p[0]==3 && p[1]==4,'non-finite offsets use finite defaults');
  p=CoordinatePair.read(['wrong',-9]);check(p[0]==0 && p[1]==-9,'malformed component does not discard valid partner');
  check(CoordinatePair.read(null)[0]==0,'missing offsets are neutral');
  for(mask in 0...16) for(story in [false,true]) for(low in [false,true]) {
   var mode=mask & 12;
   var permittedMode=mode==0 || mode==12 || (mode==4 && story) || (mode==8 && !story);
   var permittedQuality=low ? [1,3].contains(mask & 3) : [2,3].contains(mask & 3);
   check(StageVisibility.allows(mask,story,low)==(permittedMode && permittedQuality),'visibility truth table '+mask+'/'+story+'/'+low);
  }

  week('story-only',false,true);week('free-only',true,false);week('both',false,false);week('hidden',true,true);
  write('assets/shared/weeks/weekList.txt','');
  PlayState.isStoryMode=true;WeekData.reloadWeekFiles(false);
  check(WeekData.weeksList.length==2 && WeekData.weeksLoaded.exists('free-only') && WeekData.weeksLoaded.exists('both'),'freeplay reload ignores stale story global');
  PlayState.isStoryMode=false;WeekData.reloadWeekFiles(true);
  check(WeekData.weeksList.length==2 && WeekData.weeksLoaded.exists('story-only') && WeekData.weeksLoaded.exists('both'),'story reload ignores stale freeplay global');
  WeekData.reloadWeekFiles(null);check(WeekData.weeksList.length==4,'editor null mode includes hidden and both mode weeks');
  checkStoryDifficultySwitch();
  var campaignId='serein-import-123456abcdef';
  var ownWeek=campaignId+'-story-pack';
  var bundled:Dynamic=WeekData.createWeekFile();bundled.hideStoryMode=false;bundled.hideFreeplay=false;
  write('assets/shared/weeks/weekList.txt','original');
  write('assets/shared/weeks/original.json',haxe.Json.stringify(bundled));
  write('mods/'+campaignId+'/weeks/weekList.txt',ownWeek);
  write('mods/'+campaignId+'/weeks/'+ownWeek+'.json',haxe.Json.stringify(bundled));
  Paths.campaigns=[campaignId];
  for (story in [true,false]) {
   WeekData.reloadWeekFiles(story);
   check(WeekData.weeksLoaded.exists('original') && WeekData.weeksLoaded.exists(ownWeek),'Campaign does not hide built-in weeks');
   check(WeekData.weeksLoaded.get(ownWeek).folder==campaignId && WeekData.weeksLoaded.exists('both'),'Retain both imported and Psych mod week ownership');
  }
  Paths.campaigns=[];
  Mods.currentModDirectory='';
  Highscore.saveScore('same',50,1,0.5);
  Mods.currentModDirectory=campaignId;
  Highscore.saveScore('same',650,1,0.95,false,'Wife3');
  Highscore.saveScore('same',250,1,0.7,true);
  check(Highscore.formatSong('same',1)=='same','Campaign key never leaks into chart paths');
  check(Highscore.getScore('same',1,true)==250 && Highscore.getScore('same',1)==650,'Opponent scores remain independent');
  check(Highscore.getScore('same',2)==0,'A different difficulty has separate progress');
  Highscore.songScores=new Map();Highscore.songRating=new Map();Highscore.songAccuracySystem=new Map();Highscore.load();
  check(Highscore.getScore('same',1)==650 && Highscore.getRating('same',1)==0.95 && Highscore.getAccuracySystem('same',1)=='Wife3','Campaign scores reload from the save adapter');
  Mods.currentModDirectory='serein-import-eeeeeeeeeeee';
  check(Highscore.getScore('same',1)==0,'Other campaigns do not inherit an identically named song');
  Mods.currentModDirectory='selected';
  check(Highscore.getScore('same',1)==50,'Preserve historical Psych score keys');

  check(MenuSelection.difficulty(['Hard','Normal','Erect'],'Erect','Hard','Normal')==2,'per-song saved difficulty takes priority');
  check(MenuSelection.difficulty(['Erect','Normal'],null,'missing','Normal')==1,'default uses current difficulty list index');
  check(MenuSelection.difficulty(['Erect','Nightmare'],null,'Nightmare','Normal')==1,'prior difficulty persists when still present');
  check(MenuSelection.difficulty(['Only'],null,null,'Normal')==0,'custom-only difficulty remains selectable');
  check(MenuSelection.difficulty(['easy','normal'],null,null,'Normal')==1,'match a single case variant');
  check(MenuSelection.difficulty(['easy','NORMAL','normal'],'normal',null,null)==2,'choose exact key first');
  check(MenuSelection.difficulty(['easy','NORMAL','normal'],'Normal',null,null)==0,'ambiguous spelling does not select a random chart');
  check(MenuSelection.difficulty([],null,null,'Normal')==-1,'empty difficulty list has no fictitious selection');
  check(MenuSelection.nextSelectable(0,3,6,i->i==1)==1,'credits skips headings even when acceleration would cycle among headings');
  check(MenuSelection.nextSelectable(0,0,3,i->i==2)==2,'zero-change refresh cannot spin on a heading');
  check(MenuSelection.nextSelectable(0,-1,5,i->i==3)==3,'backwards heading skip preserves direction');
  check(MenuSelection.nextSelectable(0,1,3,i->false)==-1,'all headings terminates without selectable entry');
  check(MenuSelection.nextSelectable(0,1,0,i->true)==-1,'empty menu has no selected entry');

  var accepted=0,backed=0;
  var errorState=new states.ErrorState('Empty menu',null,()->backed++);errorState.create();
  errorState.controls.ACCEPT=true;errorState.update(0.016);
  check(backed==0,'missing Accept callback does not throw or invoke Back');
  errorState.controls.ACCEPT=false;errorState.controls.BACK=true;errorState.update(0.016);errorState.update(0.016);
  check(backed==1,'error menu Back transition runs once across held input');
  errorState=new states.ErrorState('Missing chart',()->accepted++,()->backed++);errorState.create();
  errorState.controls.ACCEPT=true;errorState.controls.BACK=true;errorState.update(0.016);errorState.update(0.016);
  check(accepted==1 && backed==1,'simultaneous actions cannot trigger competing routes');
  errorState=new states.ErrorState('Missing chart',()->accepted++,null);errorState.create();
  errorState.controls.BACK=true;errorState.update(0.016);
  errorState.controls.BACK=false;errorState.touchPad.buttonA.justPressed=true;errorState.update(0.016);
  check(accepted==2,'touch Accept works after missing Back callback');
  errorState=new states.ErrorState('No songs',null,()->backed++);errorState.create();
  errorState.touchPad.buttonB.justPressed=true;errorState.update(0.016);
  check(backed==2,'touch Back works on an empty-content screen');

  var drain=new backend.HealthDrain();
  var bar=drain.apply(1,0.2,0.125,1,1,100,true);
  check(bar==0.875 && drain.apply(bar,0.2,0.125,1,1,100,true)==bar,'same-time chord');
  check(drain.apply(bar,0.2,0.25,1,1,100,true)==0.75,'only additional damage for a stronger chord note');
  check(drain.apply(0.1,0.2,1,1,1,101,false)==0.1,'drain never heals');
  check(drain.apply(1,0.2,1,1,1,101,false)==0.2,'drain floor');
  check(drain.apply(1,0.2,Math.NaN,1,1,101,false)==1,'ignore invalid damage');
  drain.reset();
  check(drain.apply(1,0.2,0.125,1,1,100,true)==bar,'seek clears chords');

  var entries=['mods/selected/shaders/','mods/global-a/shaders/','mods/global-b/shaders/','mods/shaders/','assets/week/shaders/','assets/shared/shaders/'];
  for(i in 0...entries.length) AssetLoader.bundled.set(entries[i]+'demo.frag','layer-'+i);
  Mods.currentModDirectory='selected';
  for(i in 0...entries.length) {
   var src=RuntimeShaderSource.load('demo');
   check(src!=null && src[0]=='layer-'+i,'shader precedence layer '+i);
   AssetLoader.bundled.remove(entries[i]+'demo.frag');
  }
  check(RuntimeShaderSource.load('demo')==null,'missing shader reports missing');
  AssetLoader.bundled.set(entries[0]+'clean.frag','  \n');
  AssetLoader.bundled.set('mods/selected/ui/shaders/clean.frag',String.fromCharCode(0xFEFF)+'void main() {}');
  check(RuntimeShaderSource.load('clean')[0]=='void main() {}','skip blank source, remove BOM in local UI shader');
  AssetLoader.bundled.set(entries[0]+'pair.frag','active fragment');
  AssetLoader.bundled.set(entries[5]+'pair.vert','base vertex');
  var pair=RuntimeShaderSource.load('pair');
  check(pair[0]=='active fragment' && pair[1]==null,'shader pair does not mix two mod namespaces');
  backend.codename.CodenameCompat.active=true;
  AssetLoader.bundled.set('codename/shaders/pair.frag','native codename');
  check(RuntimeShaderSource.load('pair')[0]=='native codename','native Codename shader namespace remains separate');
  backend.codename.CodenameCompat.active=false;

  var vert='#version 120\nvoid main() { }';
  var frag='#version 120\nuniform float uTime;\nfloat clock = uTime;\nvoid main() { gl_FragColor = vec4(clock); }';
  var runtime=new ExposedRuntime('folder/demo');
  check(runtime.compile(vert,frag)!=null,'runtime shader reaches graphics adapter');
  #if android
  check(FlxShader.fragment.indexOf('#version 120')<0 && FlxShader.vertex.indexOf('#version 120')<0,'real runtime shader pipeline strips desktop GLSL version on GLES');
  check(FlxShader.fragment.indexOf('precision mediump float;')>=0,'runtime pipeline applies Android precision preference');
  check(FlxShader.fragment.indexOf('clock = uTime;')>FlxShader.fragment.indexOf('void main'),'runtime uniform-derived initializer moved inside main');
  #else
  check(FlxShader.fragment==frag && FlxShader.vertex==vert,'desktop program source remains unchanged');
  #end
  var builtin=new ExposedBuiltin('built-in');builtin.compile(vert,frag);
  #if android
  check(FlxShader.fragment.indexOf('#version 120')<0,'compiled built-in shader uses same GLES preparation');
  #else
  check(FlxShader.fragment==frag,'compiled built-in shader leaves desktop source unchanged');
  #end
  FlxShader.fail=true;var failures=0;
  runtime.onError=function(e:Dynamic) failures++;
  check(runtime.compile(vert,frag)==null && runtime.failed && failures==1,'driver error invokes removal callback and does not escape');
  check(FileSystem.readDirectory('logs').length==1,'shader folder name is safe for error log filename');
  for(file in FileSystem.readDirectory('logs')) FileSystem.deleteFile('logs/'+file);
  FileSystem.deleteDirectory('logs');write('logs','not a writable directory');
  var failedKey=runtime.failureKey;var calls=FlxShader.compileCalls;
  runtime.compile(vert,frag);check(failures==2 && FlxShader.compileCalls==calls,'quarantined source invokes cleanup without another driver compilation');
  var retry=new ExposedRuntime('folder/demo',frag,vert);
  check(retry.failed && retry.failureKey==failedKey,'same shader source is quarantined in a new runtime instance');
  var independent=new ExposedRuntime('folder/demo',frag+'\n// another mod',vert);
  check(!independent.failed && independent.failureKey!=failedKey,'same name with a different fragment remains independent');
  var vertexVariant=new ExposedRuntime('folder/demo',frag,vert+'\n// another vertex');
  check(!vertexVariant.failed && vertexVariant.failureKey!=failedKey,'vertex-only differences also separate failure identities');
  FlxShader.fail=false;
  check(independent.compile(vert,frag+'\n// another mod')!=null && !independent.failed,'another mod compiles after a same-name failure');
  runtime.compile(vert,frag+'\n// repaired');
  check(!runtime.failed && ErrorHandledShader.isBroken(failedKey),'source replacement clears instance failure without unquarantining old source');
  FlxShader.fail=true;
  runtime.compile(vert,frag+'\n// third source');check(failures==3,'log write failure cannot suppress shader cleanup callback');
  Sys.println('PASS: '+checks+' production-code checks ('+(#if android 'Android GLES preprocessing' #else 'desktop' #end)+'). GPU execution and full game build not covered.');
 }
}
'''

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    for platform in ('desktop', 'android'):
        with tempfile.TemporaryDirectory(prefix='serein-runtime-' + platform + '-') as temporary:
            dest = Path(temporary)
            source = dest / 'src'
            fixture = dest / 'fixture'
            fixture.mkdir()
            event_fixtures = fixture / 'event-fixtures'
            event_fixtures.mkdir()
            for events in (ROOT / 'assets/shared/data').glob('*/events.json'):
                shutil.copy2(events, event_fixtures / (events.parent.name + '.json'))
            for name, content in {**STUBS, 'SereinRuntimeRegressions.hx': HARNESS}.items():
                path = source / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content)
            for name in PRODUCTION:
                path = source / name
                path.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(ROOT / 'source' / name, path)
            command = [args.haxe, '-cp', str(source), '-cp', str(ROOT/'shared'), '-D', 'MODS_ALLOWED']
            if platform == 'android':
                command.extend(['-D', 'android'])
            subprocess.run(command + ['--run', 'SereinRuntimeRegressions'], cwd=fixture, check=True)


if __name__ == '__main__':
    main()

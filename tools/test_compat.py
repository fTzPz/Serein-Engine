#!/usr/bin/env python3
"""Exercise real chart conversion and API path code without graphics or native DLLs."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
STUBS={
 'backend/Conductor.hx':'''package backend;
typedef BPMChangeEvent = {var stepTime:Int;var songTime:Float;var bpm:Float;var ?stepCrochet:Float;}
class Conductor {}
''',
 'backend/codename/CodenameCompat.hx':'''package backend.codename;
class CodenameCompat {
 public static var active:Bool=false;
 public static var packFolder:String;
 public static var songFolder:String;
 public static function reloadChart():backend.Song.SwagSong return null;
 public static function openChart(pack:String, song:String, difficulty:String):backend.Song.SwagSong return null;
}
''',
 'import.hx':'''import states.PlayState;
import backend.Paths;
import backend.StageData;
import backend.WeekData;
import backend.Language;
import sys.FileSystem;
import sys.io.File;
using StringTools;
''',
 'backend/Paths.hx':'''package backend;
class Paths {
 public static function formatToSongPath(s:String):String return s.toLowerCase();
 public static function json(s:String):String return s;
}
''',
 'backend/StageData.hx':'''package backend;
class StageData { public static function loadDirectory(song:Dynamic):Void {} }
''',
 'backend/WeekData.hx':'''package backend;
class WeekData {
 public var songs:Array<Dynamic>;
 public var difficulties:String;
 public var folder:String;
 public static function getCurrentWeek():WeekData return null;
}
''',
 'backend/Language.hx':'''package backend;
class Language { public static function getPhrase(key:String, fallback:String):String return fallback; }
''',
 'backend/ClientPrefs.hx':'''package backend;
class TestSave {
 public var legacyModCompatibility:Bool=true;
 public var framerate:Int=60;
 public var antialiasing:Bool=true;
 public var modcharts:Bool=true;
 public function new() {}
}
class ClientPrefs { public static var data = new TestSave(); }
''',
 'states/PlayState.hx':'''package states;
class PlayState {
 public static var SONG:backend.Song.SwagSong;
 public static var storyDifficulty:Int=1;
}
''',
 'states/MainMenuState.hx':'''package states;
@:keep class MainMenuState { public function new() {} }
''',
 'objects/Note.hx':'''package objects;
class Note { public static var defaultNoteTypes = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation']; }
''',
 'lime/utils/Assets.hx':'''package lime.utils;
class Assets { public static function getText(path:String):String return null; public static function exists(path:String):Bool return false; }
''',
 'LegacyTests.hx':'''import backend.Song;
import backend.LegacyCompat;
import backend.ClientPrefs;
class LegacyTests {
 static var count:Int=0;
 static function check(value:Bool, message:String):Void {
  if(!value) throw message;
  count++;
 }
 static function main():Void {
  var old:Dynamic=haxe.Json.parse('{"player3":"gf-pixel","notes":[{"mustHitSection":false,"lengthInSteps":12,"sectionNotes":[[123.456,0,250.5,0],[200,4,0,2]]},{"mustHitSection":true,"lengthInSteps":32,"sectionNotes":[[1000,0,0,99],[1001.5,-1,"Hey!","bf","0.5"]]}]}');
  Song.convert(old);
  check(old.gfVersion=='gf-pixel','Legacy player3 must become gfVersion');
  check(!Reflect.hasField(old,'player3'),'Remove redundant player3');
  check(old.notes[0].sectionBeats==3,'12-step section length');
  check(old.notes[1].sectionBeats==8,'32-step section length');
  check(old.notes[0].sectionNotes[0][0]==123.456,'Fractional note timestamp');
  check(old.notes[0].sectionNotes[0][2]==250.5,'Fractional sustain');
  check(old.notes[0].sectionNotes[0][1]==4,'Opponent lane from old section orientation');
  check(old.notes[0].sectionNotes[1][1]==0,'Player lane from old section orientation');
  check(old.notes[0].sectionNotes[1][3]=='Hey!','Numeric note type');
  check(old.notes[1].sectionNotes[0][3]=='','Unknown numeric note type safely defaults');
  check(old.notes[1].sectionNotes.length==1,'Embedded events removed from note list');
  var historical:Dynamic=haxe.Json.parse('{"notes":[{"mustHitSection":false,"sectionBeats":0,"lengthInSteps":8,"sectionNotes":[[1,0,0,true],[2,4,0,false],[3,8,0,2],[4,9,0,true],[5,10,0,{}]]}]}');
  Song.convert(historical);
  var hn:Array<Array<Dynamic>>=historical.notes[0].sectionNotes;
  check(historical.notes[0].sectionBeats==2,'invalid beat count falls back to historical step count');
  check(hn[0][3]=='Alt Animation' && hn[1][3]=='','old Boolean note types');
  check(hn[2][1]==8 && hn[2][3]=='Hey!','GF lane stays absolute and numeric type converts');
  check(hn[3][1]==9 && hn[3][3]=='Alt Animation','GF lane Boolean type converts');
  check(hn[4][3]=='','malformed note type falls back without a dynamic comparison');
  check(old.events.length==1 && old.events[0][0]==1001.5,'Legacy embedded event time');
  check(old.events[0][1][0][0]=='Hey!','Legacy event name');
  var modern:Dynamic=haxe.Json.parse('{"song":"x","format":"psych_v1","bpm":100,"speed":1,"needsVoices":true,"player1":"bf","player2":"dad","gfVersion":"gf","events":[],"notes":[{"sectionBeats":4,"mustHitSection":false,"sectionNotes":[[1.25,0,0,""]]}]}');
  var parsed=Song.parseJSON(haxe.Json.stringify({song:modern}));
  check(parsed.notes[0].sectionNotes[0][1]==0,'Modern player lanes must not be converted twice');
  check(LegacyCompat.resolveClass('MainMenuState')==states.MainMenuState,'Root class alias');
  check(LegacyCompat.resolveClass('states.MainMenuState')==states.MainMenuState,'Modern class path');
  check(LegacyCompat.preferencePath('ClientPrefs','framerate')=='data.framerate','Old static preference');
  check(LegacyCompat.preferencePath('backend.ClientPrefs','data.framerate')=='data.framerate','Modern data path');
  check(LegacyCompat.preferencePath('ClientPrefs','globalAntialiasing')=='data.antialiasing','Old anti-aliasing name');
  ClientPrefs.data.modcharts=false;
  check(!LegacyCompat.shouldLoadScript('mods/test/data/song/modchart.lua'),'Named Lua modchart opt-out');
  check(!LegacyCompat.shouldLoadScript('mods/test/scripts/modcharts/effect.hx'),'Modchart folder opt-out');
  check(LegacyCompat.shouldLoadScript('mods/test/custom_events/Change Character.lua'),'Gameplay events stay available');
  check(LegacyCompat.shouldLoadScript('mods/test/data/song/cutscene.lua'),'Cutscenes stay available');
  ClientPrefs.data.legacyModCompatibility=false;
  check(LegacyCompat.resolveClass('MainMenuState')==null,'Disable root aliases');
  check(LegacyCompat.preferencePath('ClientPrefs','framerate')=='framerate','Disable old data mapping');
  Sys.println('PASS: '+count+' actual Haxe compatibility checks');
 }
}
'''
}

STUBS['backend/AssetLoader.hx']='package backend;class AssetLoader {public static function loadText(p:String):String return p!=null && sys.FileSystem.exists(p) ? sys.io.File.getContent(p) : lime.utils.Assets.getText(p);public static function exists(p:String,?t:openfl.utils.AssetType):Bool return p!=null && (sys.FileSystem.exists(p) || lime.utils.Assets.exists(p));}'
STUBS['openfl/utils/AssetType.hx']="package openfl.utils;enum abstract AssetType(String) {var TEXT='TEXT';}"

if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='psych-compat-test-') as temp:
        dest=Path(temp)
        for name,text in STUBS.items():
            path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
        for name in ['Song.hx', 'LegacyCompat.hx', 'Difficulty.hx', 'PSliceSongPaths.hx',
                     'ChartNoteLane.hx', 'SongTiming.hx', 'ChartCameraFocus.hx']:
            shutil.copy2(ROOT/'source/backend'/name,dest/'backend'/name)
        subprocess.run(['haxe','-cp',str(dest),'-main','LegacyTests','--interp'],check=True)

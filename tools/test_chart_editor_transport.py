#!/usr/bin/env python3
"""Run the production seek/return methods against deterministic audio doubles.

This checks chart/audio clock conversion and returning from the generator. It
does not represent an interactive device test or an audio decoder test.
"""
import os
from pathlib import Path
import subprocess
import tempfile

from audit_serein_content import block_after


ROOT = Path(__file__).resolve().parents[1]


def main():
    chart = (ROOT / 'source/states/editors/ChartingState.hx').read_text()
    generator = (ROOT / 'source/states/editors/ChartGeneratorState.hx').read_text()
    seek = block_after(chart, r'function\s+seekChartTime\s*\(')
    leave = block_after(generator, r'function\s+finishLeave\s*\(')
    harness = r'''
class Conductor { public static var offset:Float = 0; public static var songPosition:Float = 0; }
class FlxG { public static var sound = {music: new Audio()}; }
class Audio {
 public var time:Float = 0; public var length:Float = 10000; public var playing:Bool = false;
 public function new() {}
}
class FlxMath {
 public static function bound(value:Float, min:Float, max:Float):Float return Math.max(min, Math.min(max, value));
}
class SongAudioPlayback {
 public static var calls = 0; public static var at:Float = 0; public static var playing:Bool = false;
 public static var pitch:Float = 1; public static var count = 0;
 public static function sync(tracks:Array<Audio>, time:Float, active:Bool, rate:Float):Void {
  calls++;at=time;playing=active;pitch=rate;count=tracks.length;
 }
}
class ChartTransport {
 public var audioReady = true; public var playbackRate:Float = 0.75;
 var tracks = [new Audio(), new Audio(), new Audio()];
 public function new() {}
 function vocalTracks():Array<Audio> return tracks;
 public function seekChartTime(chartTime:Float):Void { SEEK_BODY }
}
class PlayState { public static var SONG:Dynamic; }
class Song { public static var chartPath:String; }
class ChartingState {
 public var reset:Bool;
 public function new(reset:Bool) { this.reset = reset; }
}
class MasterEditorMenu { public function new() {} }
class MusicBeatState {
 public static var opened:Dynamic;
 public static function switchState(value:Dynamic):Void { opened = value; }
}
class GeneratorReturn {
 public var leaving = false; public var stopped = false;
 public var returnSong:Dynamic; public var returnChartPath:String;
 public var returnPosition:Float;
 public function new(song:Dynamic, path:String, position:Float) {
  returnSong=song;returnChartPath=path;returnPosition=position;
 }
 function stopPreview():Void {stopped=true;}
 public function finishLeave():Void { LEAVE_BODY }
}
class TransportTests {
 static var checks=0;
 static function check(ok:Bool, message:String):Void {checks++;if(!ok)throw message;}
 static function near(a:Float,b:Float):Bool return Math.abs(a-b)<0.0000001;
 static function main():Void {
  var transport=new ChartTransport();
  for(offset in [-1000.5,-125.25,0.0,237.75,5000.125]) {
   Conductor.offset=offset;
   for(playing in [false,true]) for(audio in [-100.0,0.0,0.125,500.5,9999.0,12000.0]) {
    FlxG.sound.music=new Audio();FlxG.sound.music.playing=playing;
    transport.seekChartTime(audio+offset);
    var expected=Math.max(0,Math.min(9999,audio));
    check(near(FlxG.sound.music.time,expected),'instrumental seek uses audio time');
    check(near(Conductor.songPosition,expected+offset),'chart clock includes offset exactly once');
    check(near(SongAudioPlayback.at,expected)&&SongAudioPlayback.count==3,'all stems receive the same audio seek');
    check(SongAudioPlayback.playing==playing&&SongAudioPlayback.pitch==0.75,'seek preserves playback state and rate');
   }
  }
  transport.audioReady=false;var calls=SongAudioPlayback.calls;
  transport.seekChartTime(123.25);
  check(Conductor.songPosition==123.25&&SongAudioPlayback.calls==calls,'no audio remains an editable chart clock');
  transport.audioReady=true;
  for(invalid in [Math.NaN,Math.POSITIVE_INFINITY,Math.NEGATIVE_INFINITY]) {
   transport.seekChartTime(invalid);
   check(Conductor.songPosition==123.25&&SongAudioPlayback.calls==calls,'invalid seek leaves both clocks intact');
  }
  FlxG.sound.music.length=0;Conductor.offset=-20.5;transport.seekChartTime(500);
  check(FlxG.sound.music.time==0&&Conductor.songPosition==-20.5,'empty audio cannot produce a negative audio seek');
  var charts:Array<Dynamic>=[{song:'test',offset:125.5},{song:'test',offset:-67.25},{song:'test'}];
  for(song in charts) for(position in [-42.125,0.0,1250.375]) {
   var returning=new GeneratorReturn(song,'mods/test/data/test.json',position);
   returning.finishLeave();
   check(returning.leaving&&returning.stopped,'return stops generator preview');
   check(PlayState.SONG==song&&Song.chartPath=='mods/test/data/test.json','return restores the original chart and destination');
   check(Conductor.songPosition==position,'return preserves the exact chart timestamp without reapplying offset');
   check(Std.isOfType(MusicBeatState.opened,ChartingState)&&!(cast MusicBeatState.opened:ChartingState).reset,'return opens editor without resetting transport');
  }
  new GeneratorReturn(null,null,0).finishLeave();
  check(Std.isOfType(MusicBeatState.opened,MasterEditorMenu),'standalone generator returns to editor menu');
  Sys.println('PASS: '+checks+' production chart seek and generator return checks; deterministic audio doubles');
 }
}
'''.replace('SEEK_BODY', seek).replace('LEAVE_BODY', leave)
    with tempfile.TemporaryDirectory(prefix='serein-chart-transport-') as temporary:
        destination = Path(temporary)
        (destination / 'TransportTests.hx').write_text(harness)
        subprocess.run([os.environ.get('HAXE', 'haxe'), '-cp', str(destination), '--run', 'TransportTests'],
                       cwd=ROOT, check=True)


if __name__ == '__main__':
    main()

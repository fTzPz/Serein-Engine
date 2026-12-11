#!/usr/bin/env python3
"""Test the production Game Over reset against real Conductor/SongTiming.

Does not edit the project. The reset block is extracted from the actual
GameOverSubstate and executed in a small Haxe harness. Missing production reset
lines fail the regression instead of being inserted by the test.
Display/gameplay adapters are reused only to compile the production timing code.
"""
import argparse
import hashlib
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True

HARNESS = r'''import backend.Conductor;
class GameOverTimingRegression {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {checks++;if(!ok)throw message;}
 static function close(actual:Float,expected:Float,message:String):Void
  check(Math.abs(actual-expected)<1e-9,message+' ('+actual+' vs '+expected+')');
 static function enterGameOver(?callback:Void->Void):Void {
__RESET_BLOCK__
  if(callback!=null) callback();
 }
 static function main():Void {
  var song:backend.Song.SwagSong=cast {bpm:120,events:[],notes:[{sectionNotes:[],sectionBeats:4.0,mustHitSection:false}]};
  Conductor.mapBPMChanges(song);Conductor.bpm=120;Conductor.songPosition=1000;
  close(Conductor.getStep(1000),8,'initial song map gives eight steps at one second');
  Conductor.songPosition=0;Conductor.bpm=100;
  close(Conductor.getStep(1000),8,'resetting position and live BPM alone reproduces stale-map Game Over timing');
  enterGameOver();
  check(Conductor.songPosition==0 && Conductor.bpmChangeMap.length==0,'production reset releases the song map at the Game Over origin');
  check(Conductor.bpm==100 && Conductor.stepCrochet==150,'Game Over starts with the intended default BPM');
  close(Conductor.getStep(1000),20.0/3,'Game Over clock uses one hundred BPM after the two-line fix');
  check(Conductor.getStepRounded(1000)==6,'integer Game Over callback step floors the new music clock');
  var callbackRan=false;
  enterGameOver(function() {
   callbackRan=true;
   check(Conductor.bpm==100 && Conductor.bpmChangeMap.length==0,'stage/script callback runs after the independent Game Over clock is initialized');
   Conductor.bpm=150;
  });
  check(callbackRan && Conductor.bpm==150,'callback can override the Game Over BPM');
  close(Conductor.getStep(1000),10,'callback tempo controls Game Over steps');
  close(Conductor.beatToSeconds(4),1600,'callback tempo controls the inverse timing conversion');
  // Same initialization sequence as the next PlayState.create on retry.
  Conductor.mapBPMChanges(song);Conductor.bpm=Conductor.getBPMFromSeconds(0).bpm;
  check(Conductor.bpm==120 && Conductor.bpmChangeMap.length>0,'retry rebuilds the authored song map');
  close(Conductor.getStep(1000),8,'retry restores song timing after the custom Game Over BPM');
  Sys.println('RESULT: '+checks+' production Game Over timing checks passed; real Conductor/SongTiming; project unchanged.');
 }
}'''


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project',default=Path(__file__).resolve().parents[1],type=Path)
    parser.add_argument('--haxe',default=os.environ.get('HAXE','haxe'))
    args=parser.parse_args()
    root=args.project.resolve()
    live=root/'source/substates/GameOverSubstate.hx'
    original=live.read_bytes()
    original_hash=hashlib.sha256(original).hexdigest()
    text=original.decode()
    anchor='\t\tConductor.songPosition = 0;'
    reset=anchor+'\n\t\tConductor.clearBPMChanges();\n\t\tConductor.bpm = 100;'
    if text.count(anchor)!=1:
        raise SystemExit('Expected exactly one Game Over origin reset')
    if reset not in text:
        raise SystemExit('Production Game Over reset is missing the map clear or default BPM')
    if text.index(reset)>text.index("callOnScripts('onGameOverStart'"):
        raise SystemExit('Production reset must precede Game Over script callbacks')
    spec=importlib.util.spec_from_file_location('serein_runtime_fixtures',root/'tools/test_serein_runtime_regressions.py')
    fixtures=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(fixtures)
    with tempfile.TemporaryDirectory(prefix='serein-gameover-') as folder:
        dest=Path(folder)
        stubs={**fixtures.STUBS,'backend/Rating.hx':'package backend;class Rating {public var hitWindow:Float;}',
               'GameOverTimingRegression.hx':HARNESS.replace('__RESET_BLOCK__',reset)}
        for name,body in stubs.items():
            path=dest/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text(body)
        for name in ['backend/Song.hx','backend/SongTiming.hx','backend/Conductor.hx','backend/ChartCameraFocus.hx','backend/PSliceSongPaths.hx']:
            path=dest/name
            path.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(root/'source'/name,path)
        subprocess.run([args.haxe,'-cp',str(dest),'-D','MODS_ALLOWED','--run','GameOverTimingRegression'],cwd=dest,check=True,timeout=30)
    if hashlib.sha256(live.read_bytes()).hexdigest()!=original_hash:
        raise SystemExit('GameOverSubstate changed during this read-only regression')
    print('UNCHANGED GameOverSubstate SHA256 '+original_hash)


if __name__=='__main__':
    main()

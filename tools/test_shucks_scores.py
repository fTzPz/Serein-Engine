#!/usr/bin/env python3
"""Run Codename score persistence and Collection's actual score/star functions."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''
import funkin.savedata.FunkinSave;
import funkin.savedata.FunkinSave.HighscoreChange;
import hscript.Parser;
import hscript.Interp;
class ScoreTests {
 static var checks=0;
 static function check(ok:Bool,why:String) {if(!ok) throw why;checks++;}
 static function main() {
  var C=backend.codename.CodenameCompat;
  var first={score:1500,accuracy:0.95,misses:0,hits:['sick'=>10],date:'2026-10-11'};
  check(FunkinSave.getSongHighscore('SHUCKS','NORMAL').date==null,'missing score defaults');
  check(FunkinSave.setSongHighscore('SHUCKS','NORMAL','',first),'first score saved');
  check(!FunkinSave.setSongHighscore('shucks','normal','',{score:100,accuracy:0.5,misses:3,hits:[],date:'now'}),'lower score keeps high score');
  check(FunkinSave.getSongHighscore('shucks','normal').score==1500,'case and default variation normalized');
  var opponent={score:2000,accuracy:0.98,misses:0,hits:['sick'=>20],date:'now'};
  FunkinSave.setSongHighscore('shucks','normal','',opponent,[COpponentMode]);
  check(FunkinSave.getSongHighscore('shucks','normal','',[COpponentMode]).score==2000,'opponent score independent');
  check(FunkinSave.getSongHighscore('shucks','normal').score==1500,'normal score remains independent');
  FunkinSave.load();
  check(FunkinSave.getSongHighscore('shucks','normal','',[COpponentMode]).score==2000,'score enum and hits survive save reload');
  check(FunkinSave.getSongHighscore('shucks','normal').hits.get('sick')==10,'hit map survives reload');
  C.packFolder='Other Mod';
  check(!FunkinSave.highscores.iterator().hasNext(),'different pack has isolated scores');
  C.packFolder='Shucks Collection 3.4';
  check(FunkinSave.getSongHighscore('shucks','normal').score==1500,'return to pack restores scores');
  var source=sys.io.File.getContent(Sys.args()[0]);
  var parser=new Parser();parser.allowTypes=true;
  var interp=new Interp();
  interp.variables.set('FunkinSave',FunkinSave);interp.variables.set('Type',Type);
  interp.variables.set('secretSongName','mistrustful');
  for(name in ['findHighscore','countTotalStars']) {
   var start=source.indexOf('function '+name+'(');
   var opening=source.indexOf('{',start),depth=1,end=opening+1;
   while(depth>0) {var c=source.charAt(end++);if(c=='{') depth++;if(c=='}') depth--;}
   interp.execute(parser.parseString(source.substring(start,end)));
  }
  var find=interp.variables.get('findHighscore');
  check(Reflect.callMethod(null,find,['shucks','normal',false]).score==1500,'actual Collection normal score lookup');
  check(Reflect.callMethod(null,find,['shucks','normal',true]).score==2000,'actual Collection opponent score lookup');
  check(Reflect.callMethod(null,interp.variables.get('countTotalStars'),[])==2,'actual Collection star counter sees both mode scores');
  check(flixel.FlxG.save.flushes==2,'persistent writes happen only when score improves');
  Sys.println('PASS: '+checks+' actual Codename persistence/Collection score checks');
 }
}
'''

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('menu',type=Path)
    args=parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='psych-shucks-scores-') as directory:
        dest=Path(directory)
        files={
            'flixel/FlxG.hx': 'package flixel;class FlxG {public static var save=new FakeSave();} class FakeSave {public var data:Dynamic={};public var flushes=0;public function new() {} public function flush(){flushes++;return true;}}',
            'backend/codename/CodenameCompat.hx': 'package backend.codename;class CodenameCompat {public static var packFolder="Shucks Collection 3.4";}',
            'ScoreTests.hx': HARNESS,
        }
        for name,text in files.items():
            path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
        path=dest/'funkin/savedata/FunkinSave.hx';path.parent.mkdir(parents=True)
        shutil.copy2(ROOT/'source/funkin/savedata/FunkinSave.hx',path)
        subprocess.run(['haxe','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'--run','ScoreTests',str(args.menu.resolve())],check=True)

if __name__=='__main__':
    main()

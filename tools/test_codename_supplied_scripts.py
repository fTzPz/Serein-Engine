#!/usr/bin/env python3
"""Execute selected unchanged supplied scripts with the production script bridge.

Flixel/display objects are doubles. This proves event and live-state mutations;
it does not replace testing graphics, audio playback and custom menus on Windows.
"""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from test_codename_architecture import FILES as DOUBLES

ROOT=Path(__file__).resolve().parents[1]
HARNESS=r'''import backend.codename.CodenameScripting as S;
import backend.codename.CodenameCompat as C;
import backend.codename.CodenameBindings as B;
import backend.codename.CodenameModAssets as A;
class SuppliedScriptTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function main():Void {
  C.activeRoot=Sys.args()[0];A.mount(C.activeRoot);S.mount(C.activeRoot);
  C.chart.noteTypes=['Alt Anim Note','No Anim Note'];
  var game=new PlayState();PlayState.instance=game;FlxG.state=game;S.beginGameplay(game);
  check(S.gameplay.scripts.length==5,'all selected actual scripts loaded');
  var note=new objects.Note();note.noteType='Alt Anim Note';
  S.dispatch('goodNoteHitPre',[note]);check(note.animSuffix=='-alt','actual Alt Anim Note changes animation suffix');
  check(!note.codenameEnableCamZooming,'actual tutorial script disables hit camera zoom');
  note.animSuffix='';S.dispatch('noteMiss',[note]);check(note.animSuffix=='miss-alt','actual Alt Anim Note miss suffix');
  note.noteType='No Anim Note';note.noAnimation=false;
  S.dispatch('opponentNoteHitPre',[note]);check(note.noAnimation,'actual No Anim Note cancels CPU animation');
  note.noAnimation=false;S.dispatch('noteMiss',[note]);check(note.noAnimation,'actual No Anim Note cancels miss animation');
  check(note.noMissAnimation,'miss cancellation reaches the separate Psych miss flag');
  game.curBeat=16;S.dispatch('onBeatHit');check(game.gfSpeed==2,'actual fresh script changes live GF speed');
  game.curBeat=48;S.dispatch('onBeatHit');check(game.gfSpeed==1,'actual fresh script restores live GF speed');
  game.curBeat=120;S.dispatch('onBeatHit');check(game.camZoomingInterval==2,'actual winter script changes zoom interval');
  game.curBeat=153;S.dispatch('onBeatHit');check(game.camZoomingInterval==4,'actual winter script restores zoom interval');
  var lines=C.scriptLines,count=0;for(line in lines) {count++;check(line==lines.members[count-1],'line iterator retains live objects');}
  check(count==3,'iterate all native lines');
  check(B.errors.length==0 && S.gameplay.errors.length==0,'selected actual callbacks execute without errors');
  S.unmount();Sys.println('PASS: '+checks+' actual supplied-script callback checks');
 }
}'''

if __name__=='__main__':
    pack=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else ROOT
    with tempfile.TemporaryDirectory(prefix='psych-codename-real-callbacks-') as temp:
        dest=Path(temp)
        for name,text in DOUBLES.items():
            if name.startswith('mod/') or name=='ArchitectureTests.hx':continue
            if name=='states/PlayState.hx':text=text.replace('public var curBeat=12;', 'public var gfSpeed=1;public var camZoomingInterval=4;public var curBeat=12;')
            if name=='objects/Note.hx':text=text.replace('public var codenameLine:Int=-1;', 'public var noMissAnimation=false;public var animSuffix="";public var codenameEnableCamZooming=true;public var codenameRating:Dynamic;public var codenameLine:Int=-1;')
            path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
        for name in ['CodenameScript','CodenameSpriteTools','CodenameScriptSource','CodenameScriptPack','CodenameScripting','CodenameModAssets','CodenameModLayout','CodenameModState','CodenameStage','CodenameData']:
            shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',dest/'backend/codename'/f'{name}.hx')
        fixtures={
            'data/notes/Alt Anim Note.hx':'data/notes/Alt Anim Note.hx',
            'data/notes/No Anim Note.hx':'data/notes/No Anim Note.hx',
            'songs/test/scripts/fresh.hx':'songs/fresh/scripts/gf-speed.hx',
            'songs/test/scripts/winter.hx':'songs/winter horrorland/scripts/funniBump.hx',
            'songs/test/scripts/tutorial.hx':'songs/tutorial/scripts/zoom.hx',
        }
        for target,source in fixtures.items():
            path=dest/'mod'/target;path.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(pack/'assets'/source,path)
        (dest/'SuppliedScriptTests.hx').write_text(HARNESS)
        subprocess.run(['haxe','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'-D','HSCRIPT_ALLOWED','-D','hscriptPos','--run','SuppliedScriptTests',str(dest/'mod')],cwd=dest,check=True)

#!/usr/bin/env python3
"""Exercise production Codename audio lookup against real mod files and overlays."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HARNESS = r'''import backend.codename.CodenameAudio as Audio;
import backend.codename.CodenameModAssets as Assets;
using StringTools;
class AudioTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  var root=Sys.args()[0],song="My Song";Assets.mount(root);
  var chart:Dynamic={strumLines:[{type:0,vocalsSuffix:"-dad"},{type:1,vocalsSuffix:"bf"},{type:2,vocalsSuffix:"duet"}]};
  check(Audio.find(false,"","",null,null,"Voices","Opponent")==null,"inactive Psych context cannot construct songs//song");
  check(Audio.line(false,"","",null,0)==null,"inactive line lookup is harmless");
  check(Audio.find(true,"","normal",chart,null,"Inst")==null,"mounted mod before song selection has no audio path");
  check(Audio.find(true,null,"normal",chart,null,"Inst")==null,"null song has no audio path");
  check(Audio.find(false,song,"hard",chart,null,"Inst")==null,"inactive lookup ignores even a valid mounted song");
  check(Audio.find(true,song,"hard",chart,null,"Inst")==root+"/songs/My Song/song/Inst-hard.ogg","difficulty instrumental uses native song directory");
  check(Audio.find(true,song,"normal",chart,null,"Inst")==root+"/songs/My Song/song/Inst.ogg","generic instrumental fallback");
  check(Audio.find(true,song,"hard",chart,null,"Voices","Opponent").endsWith("Voices-dad-hard.ogg"),"native opponent suffix and difficulty");
  check(Audio.find(true,song,"hard",chart,null,"Voices","Player").indexOf("[HIGH]")>=0,"vocal stem honors addon priority");
  check(Audio.find(true,song,"normal",chart,null,"Voices","Player").endsWith("Voices-bf.ogg"),"player suffix without difficulty file");
  check(Audio.line(true,song,"hard",chart,2).endsWith("Voices-duet-hard.ogg"),"additional strumline audio");
  check(Audio.line(true,song,"normal",chart,2).endsWith("Voices-duet.ogg"),"additional strumline fallback");
  check(Audio.line(true,song,"hard",chart,-1)==null,"negative line index");
  check(Audio.line(true,song,"hard",chart,3)==null,"missing line index");
  check(Audio.line(true,song,"hard",null,0)==null,"missing chart");
  check(Audio.line(true,song,"hard",{song:{notes:[]}},0)==null,"wrapped Psych chart has no native strumline");
  check(Audio.find(true,song,"",chart,null,"Inst").endsWith("/Inst.ogg"),"empty difficulty never selects Inst-.ogg");
  check(Audio.find(true,song,"",null,null,"Voices","Opponent").endsWith("/Voices-Opponent.ogg"),"empty difficulty never selects Voices-Opponent-.ogg");
  check(Audio.line(true,song,"",chart,2).endsWith("/Voices-duet.ogg"),"empty difficulty in extra stem");
  check(Audio.find(true,song,"normal",null,null,"Voices","Player").endsWith("/Voices.ogg"),"shared vocals on player channel");
  check(Audio.find(true,song,"normal",null,null,"Voices","Opponent").endsWith("/Voices-Opponent.ogg"),"explicit opponent split vocals");
  check(Audio.find(true,"Shared Song","hard",null,null,"Voices","Opponent")==null,"shared vocals never duplicated onto opponent channel");
  check(Audio.find(true,"Shared Song","hard",null,null,"Voices","Player").endsWith("/Voices.ogg"),"shared-only song loads on player channel");
  check(Audio.find(true,song,"hard",null,{instSuffix:"mix"},"Inst").endsWith("/Inst-mix-hard.ogg"),"metadata instrumental suffix");
  check(Audio.find(true,song,"hard",null,{vocalsSuffix:"mix"},"Voices","Player").endsWith("/Voices-mix-hard.ogg"),"metadata vocal suffix");
  check(Audio.find(true,song,null,chart,null,"Inst").endsWith("/Inst.ogg"),"null difficulty has generic fallback");
  check(Audio.find(true,"Missing Song","hard",chart,null,"Inst")==null,"missing optional audio returns null");
  check(Audio.find(true,song,"hard",null,{instSuffix:"../../secret"},"Inst").endsWith("/Inst-hard.ogg"),"unsafe suffix is skipped without escaping the mod");
  var rejected=false;try Audio.find(true,"../My Song","hard",chart,null,"Inst") catch(e:Dynamic) rejected=true;
  check(rejected,"song traversal remains rejected");
  Sys.println("PASS: "+count+" production Codename audio path checks");
 }
}'''

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='psych-codename-audio-') as temporary:
        dest = Path(temporary)
        package = dest/'backend/codename'
        package.mkdir(parents=True)
        for name in ['CodenameAudio', 'CodenameData', 'CodenameModAssets','CodenameModLayout']:
            shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx', package/f'{name}.hx')
        (dest/'AudioTests.hx').write_text(HARNESS)
        mod = dest/'codename_mods/Test Pack'
        names = ['Inst.ogg', 'Inst-hard.ogg', 'Inst-.ogg', 'Voices.ogg', 'Voices-dad-hard.ogg',
                 'Voices-bf-hard.ogg', 'Voices-bf.ogg', 'Voices-duet-hard.ogg', 'Voices-duet.ogg',
                 'Voices-Opponent.ogg', 'Voices-Opponent-.ogg', 'Inst-mix-hard.ogg', 'Voices-mix-hard.ogg']
        for name in names:
            p = mod/'songs/My Song/song'/name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(b'fixture')
        for relative in ['songs/Shared Song/song/Voices.ogg', 'addons/[HIGH] Audio/songs/My Song/song/Voices-bf-hard.ogg']:
            p = mod/relative
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(b'fixture')
        subprocess.run(['haxe', '-cp', str(dest), '--run', 'AudioTests', str(mod)], cwd=dest, check=True)

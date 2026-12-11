#!/usr/bin/env python3
"""Reproduce Codename pitch arguments through the production interpreter."""
from pathlib import Path
import shutil, subprocess, tempfile
from test_codename_architecture import FILES as DOUBLES

ROOT=Path(__file__).resolve().parents[1]
FILES=dict(DOUBLES)
FILES['flixel/system/frontEnds/SoundFrontEnd.hx']='''package flixel.system.frontEnds;
class SoundFrontEnd {
 public var callback:Void->Void;public var asset:Dynamic;public var volume:Float;public var group:Dynamic;
 public function new() {}
 public function play(asset:Dynamic,volume:Float=1,looped:Bool=false,?group:Dynamic,autoDestroy:Bool=true,?callback:Void->Void):Dynamic {
  this.callback=callback;this.asset=asset;this.volume=volume;this.group=group;return {pitch:1.0};
 }
}
'''
FILES['SoundCallTests.hx']='''import backend.codename.CodenameScript.CodenameInterp;
class SoundCallTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main() {
  var sound=new flixel.system.frontEnds.SoundFrontEnd();var interp=new CodenameInterp();
  var parser=new hscript.Parser();interp.variables.set("sound",sound);
  interp.execute(parser.parseString('var pitched=sound.play("insanity-note.ogg",0.7,false,null,true,0.75);'));
  check(interp.variables.get("pitched").pitch==0.75,"Dustin sixth numeric argument sets pitch");
  check(sound.callback==null,"numeric pitch is never retained as a callback");
  check(sound.volume==0.7 && sound.asset=="insanity-note.ogg","asset and volume retained");
  interp.execute(parser.parseString('var completed=false;var legacy=sound.play("legacy.ogg",1,false,null,true,function() completed=true);'));
  check(interp.variables.get("legacy").pitch==1,"legacy callback keeps default pitch");
  sound.callback();check(interp.variables.get("completed"),"legacy completion callback remains callable");
  interp.execute(parser.parseString('var newer=false;var both=sound.play("modern.ogg",1,false,null,true,1.25,function() newer=true);'));
  sound.callback();check(interp.variables.get("both").pitch==1.25 && interp.variables.get("newer"),"pitch and completion callback together");
  interp.execute(parser.parseString('var plain=sound.play("plain.ogg");'));
  check(interp.variables.get("plain").pitch==1 && sound.callback==null,"one-argument calls preserve defaults");
  var rejected=false;try interp.execute(parser.parseString('sound.play("bad.ogg",1,false,null,true,-1);')) catch(e:Dynamic) rejected=true;
  check(rejected,"invalid pitch rejected before native audio");
  Sys.println("PASS: "+count+" production HScript sound-signature checks (audio double)");
 }
}
'''
with tempfile.TemporaryDirectory(prefix='codename-sound-') as tmp:
 dest=Path(tmp)
 for name,value in FILES.items():
  p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(value)
 for name in ['CodenameScript','CodenameSpriteTools','CodenameScriptSource','CodenameScriptPack','CodenameScripting',
              'CodenameModAssets','CodenameModLayout','CodenameModState','CodenameStage','CodenameData']:
  shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',dest/'backend/codename'/f'{name}.hx')
 subprocess.run(['haxe','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'-D','HSCRIPT_ALLOWED',
                 '--run','SoundCallTests'],cwd=dest,check=True)

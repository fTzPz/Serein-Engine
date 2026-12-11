#!/usr/bin/env python3
"""Exercise TankErect's production mask setup/event/cleanup without a GPU.

The relevant method bodies are extracted verbatim; sprite/shader doubles expose
their state. This tests event timing and retry cleanup, not rendered shader output.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
from audit_serein_content import active_haxe_source, block_after


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=shutil.which('haxe'))
    args = parser.parse_args()
    if not args.haxe:
        parser.error('Haxe is required; pass --haxe with the executable path')
    root = Path(__file__).resolve().parents[1]
    source = active_haxe_source((root / 'source/states/stages/pslice/erect/TankErect.hx').read_text(), {'android', 'cpp', 'sys', 'mobile'})
    event = block_after(source, r'function\s+eventCalled\s*\(')
    apply = block_after(source, r'function\s+applyShader\s*\(')
    destroy = block_after(source, r'function\s+destroy\s*\(')
    harness = '''using StringTools;
class TankHarness extends Base {
 public var tankmanRim:DropShadowShader;
 public var dad = new Character("tankman");
 public var boyfriend = new Character("pico-playable");
 public var gf = new Character("gf-tankmen");
 public function new() {super();}
 public function eventCalled(eventName:String, value1:String, value2:String, flValue1:Null<Float>, flValue2:Null<Float>, strumTime:Float):Void {''' + event + '''}
 public function applyShader(sprite:FlxSprite, char_name:String):Void {''' + apply + '''}
 override public function destroy():Void {''' + destroy + '''}
}
class Base {public var destroyed=false; public function new() {} public function destroy():Void {destroyed=true;}}
class VsliceOptions {public static var SHADERS=true;}
class FlxSprite {
 public var shader:DropShadowShader;
 public var frame:Dynamic = {};
 public var animation:{callback:Dynamic} = {callback:null};
 public function new() {}
}
class Character extends FlxSprite {public var curCharacter:String;public function new(name:String) {super();curCharacter=name;}}
class Paths {public static function image(key:String):{bitmap:String} return {bitmap:key};}
class DropShadowShader {
 public var useAltMask=false;
 public var altMaskImage:Dynamic;
 public var maskThreshold:Float=0;
 public var threshold:Float=0;
 public var angle:Float=0;
 public var distance:Float=0;
 public var strength:Float=0;
 public var color:Int=0;
 public var attachedSprite:FlxSprite;
 public function new() {}
 public function setAdjustColor(a:Float,b:Float,c:Float,d:Float):Void {}
 public function updateFrameInfo(frame:Dynamic):Void {}
}
'''
    test = '''import TankHarness;
import TankHarness.VsliceOptions;
class TestMask {
 static var checks=0;
 static function check(value:Bool,label:String):Void {if(!value)throw label;checks++;}
 static function event(t:TankHarness,name:String):Void {t.eventCalled(name,"dad","",null,null,0);}
 static function main():Void {
  var t=new TankHarness();event(t,"EnableMask");check(t.tankmanRim==null,"no rim is safe");
  t.applyShader(t.dad,t.dad.curCharacter);check(t.tankmanRim==t.dad.shader && !t.tankmanRim.useAltMask,"current opponent rim recorded");
  t.dad.curCharacter="tankman-bloody";event(t,"Change Character");
  check(t.tankmanRim==t.dad.shader,"changed opponent replaces rim");
  check(t.tankmanRim.altMaskImage=="erect/masks/tankmanCaptainBloody_mask" && t.tankmanRim.maskThreshold==1,"authentic mask binding");
  check(!t.tankmanRim.useAltMask,"bloody mask waits for event");
  event(t,"EnableMask");check(t.tankmanRim.useAltMask,"event enables mask");
  var saved=t.tankmanRim;t.applyShader(t.gf,t.gf.curCharacter);check(t.tankmanRim==saved && t.gf.shader.useAltMask,"GF does not replace dad rim");
  event(t,"EnableMask");check(t.tankmanRim==saved && t.tankmanRim.useAltMask,"repeated event is stable");
  t.destroy();check(!saved.useAltMask && t.tankmanRim==null && t.destroyed,"retry teardown resets and releases mask");
  t=new TankHarness();t.dad.curCharacter="tankman-bloody";t.applyShader(t.dad,t.dad.curCharacter);check(!t.tankmanRim.useAltMask,"fresh retry starts disabled");
  VsliceOptions.SHADERS=false;event(t,"EnableMask");check(!t.tankmanRim.useAltMask,"disabled shaders ignore event");
  saved=t.tankmanRim;event(t,"Change Character");check(t.tankmanRim==saved,"disabled shaders skip recreation");
  t=new TankHarness();t.applyShader(t.dad,"tankman-bloody");event(t,"EnableMask");check(t.dad.shader==null && t.tankmanRim==null,"no-shader stage is safe");
  VsliceOptions.SHADERS=true;t.applyShader(null,"tankman-bloody");check(t.tankmanRim==null,"missing sprite is safe");
  Sys.println("PASS "+checks+" production EnableMask lifecycle checks");
 }
}
'''
    with tempfile.TemporaryDirectory(prefix='serein-mask-') as directory:
        work = Path(directory)
        (work / 'TankHarness.hx').write_text(harness)
        (work / 'TestMask.hx').write_text(test)
        result = subprocess.run([args.haxe, '-cp', str(work), '--main', 'TestMask', '--interp'],
                                cwd=root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=False)
        print(result.stdout, end='')
        if result.returncode:
            return result.returncode
    mask = root / 'assets/week_assets/week7/images/erect/masks/tankmanCaptainBloody_mask.png'
    data = mask.read_bytes()
    assert data.startswith(b'\x89PNG\r\n\x1a\n')
    events = json.loads((root / 'assets/shared/data/stress-(pico-mix)/events.json').read_text())
    events = events['song'] if isinstance(events.get('song'), dict) else events
    mask_events = [(row[0], entry) for row in events['events'] for entry in row[1] if entry[0]=='EnableMask']
    assert mask_events == [(61982, ['EnableMask', '', ''])], mask_events
    print('PASS original EnableMask event at 61982 ms and supplied PNG ' + hashlib.sha256(data).hexdigest())
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

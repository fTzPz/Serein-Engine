#!/usr/bin/env python3
"""Test the actual narrow SetHealthIcon event branch and restored chart payload."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=shutil.which('haxe'))
    args = parser.parse_args()
    if not args.haxe:
        parser.error('Haxe is required; pass --haxe with the executable path')
    root = Path(__file__).resolve().parents[1]
    text = (root / 'source/states/stages/pslice/scripts/VSliceEvents.hx').read_text()
    branch = text[text.index("case 'SetHealthIcon':"):text.index("case 'Vslice Scroll Speed':")]
    source = '''using StringTools;
class IconHarness {
 public var game:{iconP1:Icon,iconP2:Icon};
 public function new() {game={iconP1:new Icon(),iconP2:new Icon()};}
 public function fire(eventName:String,value1:String,value2:String):Void {switch(eventName) {
''' + branch + '''}}
}
class Icon {
 public var values:Array<String>=[];
 public function new() {}
 public function changeIcon(id:String):Void {values.push(id);}
}
'''
    test = '''class TestIcon {
 static var checks=0;
 static function check(value:Bool,label:String):Void {if(!value)throw label;checks++;}
 static function main():Void {
  var h=new IconHarness();h.fire("SetHealthIcon","0","bf");check(h.game.iconP1.values.join(",")=="bf" && h.game.iconP2.values.length==0,"char0 routes player");
  h=new IconHarness();h.fire("SetHealthIcon","1","tankman-bloody");check(h.game.iconP2.values.join(",")=="tankman-bloody" && h.game.iconP1.values.length==0,"char1 routes opponent");
  for(v in ["2","-1","1.0","dad","NaN",""])h.fire("SetHealthIcon",v,"bad");check(h.game.iconP2.values.length==1 && h.game.iconP1.values.length==0,"unsupported selectors ignored");
  h.fire("SetHealthIcon",null,"bad");check(h.game.iconP2.values.length==1 && h.game.iconP1.values.length==0,"null selector ignored");
  h.fire("SetHealthIcon","1",null);h.fire("SetHealthIcon","1","");h.fire("SetHealthIcon","1","  ");check(h.game.iconP2.values.length==1,"missing id not invented");
  h.fire("SetHealthIcon"," 1 "," tankman-bloody ");check(h.game.iconP2.values[1]=="tankman-bloody","trim valid strings");
  h.fire("Unrelated","1","bad");check(h.game.iconP2.values.length==2,"unrelated events ignored");
  h.game.iconP1=null;h.fire("SetHealthIcon","0","bf");check(h.game.iconP1==null,"missing player icon safe");
  h.game.iconP2=null;h.fire("SetHealthIcon","1","tankman-bloody");check(h.game.iconP2==null,"missing opponent icon safe");
  Sys.println("PASS "+checks+" production SetHealthIcon dispatch checks");
 }
}
'''
    with tempfile.TemporaryDirectory(prefix='serein-icon-') as directory:
        work = Path(directory)
        (work / 'IconHarness.hx').write_text(source)
        (work / 'TestIcon.hx').write_text(test)
        result = subprocess.run([args.haxe, '-cp', str(work), '--main', 'TestIcon', '--interp'], cwd=root,
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=False)
        print(result.stdout, end='')
        if result.returncode:
            return result.returncode
    data = json.loads((root / 'assets/shared/data/stress-(pico-mix)/events.json').read_text())
    data = data['song'] if isinstance(data.get('song'), dict) else data
    events = [(row[0], event) for row in data['events'] for event in row[1] if event[0]=='SetHealthIcon']
    assert events == [(64500, ['SetHealthIcon', '1', 'tankman-bloody'])], events
    icon = (root / 'assets/shared/images/icons/icon-tankman-bloody.png').read_bytes()
    assert icon.startswith(b'\x89PNG\r\n\x1a\n')
    print('PASS restored primary payload at 64500 ms and provided icon PNG ' + hashlib.sha256(icon).hexdigest())
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

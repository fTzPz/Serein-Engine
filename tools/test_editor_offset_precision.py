#!/usr/bin/env python3
"""Exercise actual editor offset commit blocks and JSON printers without a UI.

AnimArray is copied verbatim from Character.hx. Graphics adapters only record
position and addOffset calls. This checks integer JSON compatibility and exact
fractional values through commit/copy/serialization, not full editor rendering.
"""
from pathlib import Path
import json
import re
import shutil
import subprocess
import tempfile
from audit_serein_content import block_after

ROOT = Path(__file__).resolve().parents[1]


def main():
    character = (ROOT/'source/objects/Character.hx').read_text()
    character_editor = (ROOT/'source/states/editors/CharacterEditorState.hx').read_text()
    stage_editor = (ROOT/'source/states/editors/StageEditorState.hx').read_text()
    typedef = re.search(r'typedef AnimArray\s*=\s*\{.*?\n\}', character, re.S).group(0)
    stage_commit = block_after(stage_editor, r'if\s*\(\s*changedOffset\s*\)')
    pattern = r'if\s*\(\s*(?:changedOffset\s*&&\s*)?anim\s*!=\s*null\s*&&\s*anim.offsets\s*!=\s*null\s*\)'
    character_commits = [block_after(character_editor[m.start():], pattern)
                         for m in re.finditer(pattern, character_editor)]
    assert len(character_commits) == 3, 'Expected mouse, held-key and touch offset commit blocks'
    methods = '\n'.join(f'public function apply{i}(anim:AnimArray):Void {{ {body} }}'
                        for i, body in enumerate(character_commits))
    call_methods = ''.join(f'c.apply{i}(item);check(item.offsets[0]==pair[0] && item.offsets[1]==pair[1],"character commit {i} preserves fractions");'
                           for i in range(len(character_commits)))
    harness = '''import objects.Character.AnimArray;
import states.editors.content.PsychJsonPrinter;
class OffsetSprite {
 public var offset = {x:0.0,y:0.0};
 public var animOffsets:Map<String,Array<Float>>=[];
 public function new() {}
 public function addOffset(name:String,x:Float,y:Float):Void animOffsets[name]=[x,y];
}
class StageCommit {
 public var spr=new OffsetSprite();public var target:{animations:Array<AnimArray>};
 public var curAnim=0;public var anim="idle";
 public var animsTxtGroup={members:[{text:""}]};
 public function new(item:AnimArray) target={animations:[item]};
 public function apply():Void {var offsets = spr.animOffsets;''' + stage_commit + '''}
}
class CharacterCommit {
 public var character=new OffsetSprite();public var unsavedProgress=false;
 public function new() {} public function updateText():Void {}
''' + methods + '''}
class OffsetTests {
 static var count=0;
 static function check(ok:Bool,label:String):Void {if(!ok)throw label;count++;}
 static function main():Void {
  var originals:Array<Dynamic>=haxe.Json.parse(sys.io.File.getContent(Sys.args()[0]));
  for(raw in originals) {
   var typed:AnimArray=cast raw;
   var copied:Array<Float>=typed.offsets.copy();
   check(copied[0]==raw.offsets[0] && copied[1]==raw.offsets[1],"existing authored offsets remain exact as Float");
  }
  for(pair in [[-1.25,2.875],[0.0,-0.125],[100000.0625,-12345.25],[7.0,-3.0]]) {
   var item:AnimArray={anim:"idle",name:"Idle",fps:24,loop:false,indices:[],offsets:[0,0]};
   var s=new StageCommit(item);s.spr.offset={x:pair[0],y:pair[1]};s.apply();
   check(item.offsets[0]==pair[0] && item.offsets[1]==pair[1],"stage commit preserves fractional offsets");
   check(s.spr.animOffsets["idle"][0]==pair[0] && s.spr.animOffsets["idle"][1]==pair[1],"stage sprite and saved values agree");
   var c=new CharacterCommit();c.character.offset={x:pair[0],y:pair[1]};
''' + call_methods + '''
   var compact=PsychJsonPrinter.print({animations:[item]},["offsets"]);
   var roundtrip:Dynamic=haxe.Json.parse(compact);
   check(roundtrip.animations[0].offsets[0]==pair[0] && roundtrip.animations[0].offsets[1]==pair[1],"character JSON serialization preserves fractions");
   roundtrip=haxe.Json.parse(haxe.Json.stringify({objects:[{animations:[item]}]}));
   check(roundtrip.objects[0].animations[0].offsets[0]==pair[0] && roundtrip.objects[0].animations[0].offsets[1]==pair[1],"stage JSON serialization preserves fractions");
  }
  Sys.println("PASS: "+count+" editor offset precision checks, including "+originals.length+" existing authored pairs");
 }
}'''
    originals = []
    def collect(value):
        if isinstance(value, dict):
            if isinstance(value.get('anim'), str) and isinstance(value.get('name'), str) and isinstance(value.get('offsets'), list):
                originals.append(value)
            for child in value.values():
                collect(child)
        elif isinstance(value, list):
            for child in value:
                collect(child)
    for path in (ROOT/'assets').rglob('*.json'):
        if path.parent.name in ('characters', 'stages'):
            collect(json.loads(path.read_text()))
    with tempfile.TemporaryDirectory(prefix='serein-editor-offsets-') as temporary:
        root=Path(temporary)
        (root/'objects').mkdir()
        (root/'objects/Character.hx').write_text('package objects;\n'+typedef)
        destination=root/'states/editors/content/PsychJsonPrinter.hx'
        destination.parent.mkdir(parents=True)
        shutil.copy2(ROOT/'source/states/editors/content/PsychJsonPrinter.hx',destination)
        (root/'OffsetTests.hx').write_text(harness)
        (root/'authored.json').write_text(json.dumps(originals))
        subprocess.run(['haxe','-cp',str(root),'--run','OffsetTests',str(root/'authored.json')],check=True,cwd=ROOT)


if __name__ == '__main__':
    main()

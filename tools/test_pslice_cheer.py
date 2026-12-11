#!/usr/bin/env python3
"""Run actual cheer helper and extracted production hit-animation blocks in Haxe.

Character/Note test doubles expose animation calls and guard values; this is not
a Flixel rendering test. Production animation blocks are extracted verbatim.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from audit_serein_content import block_after


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=shutil.which('haxe'))
    args = parser.parse_args()
    if not args.haxe:
        parser.error('Haxe is required; pass --haxe with the executable path')
    root = Path(__file__).resolve().parents[1]
    play = (root / 'source/states/PlayState.hx').read_text()
    good = block_after(play, r'function\s+goodNoteHit\s*\(')
    good_animation = block_after(good, r'if\s*\(\s*!note\.noAnimation\s*\)')
    opponent = block_after(play, r'function\s+opponentNoteHit\s*\(')
    opponent_animation = opponent[opponent.index('var characterToAnimate:Character'):opponent.index('setNoteVocalVolume(note, 1)')]
    gf = block_after(play, r'function\s+gfNoteHit\s*\(')
    gf_animation = block_after(gf, r'else\s+if\s*\(\s*gf\s*!=\s*null\s*&&\s*!note\.noAnimation\s*\)')
    spooky = (root / 'source/states/stages/pslice/erect/SpookyMansionErect.hx').read_text()
    ghost_animation = block_after(spooky, r'function\s+playGhostHit\s*\(')
    for text in [good_animation, opponent_animation, gf_animation, ghost_animation]:
        assert 'PSliceNoteAnimations.tryCheer' in text
    harness = '''import objects.Character;
import objects.Note;
class Harness {
 public var boyfriend = new Character();
 public var dad = new Character();
 public var gf:Character = new Character();
 public var gfGhost:Character = new Character();
 public var playOpponent = false;
 var singAnimations = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
 public function new() {}
 public function good(note:Note):Void { if (!note.noAnimation) {''' + good_animation + '''} }
 public function opponent(note:Note):Void {''' + opponent_animation + '''}
 public function gfHit(note:Note):Void { if (gf != null && !note.noAnimation) {''' + gf_animation + '''} }
 public function ghost(note:Note, character:Character):Void {''' + ghost_animation + '''}
}
'''
    character = '''package objects;
class Character {
 public var holdTimer:Float = 9;
 public var heyTimer:Float = 9;
 public var specialAnim = false;
 public var calls:Array<String> = [];
 public var hasCheer = true;
 public var animation:{exists:String->Bool};
 public function new() { animation = {exists:function(name:String):Bool return hasAnimation(name)}; }
 public function hasAnimation(name:String):Bool return name != "cheer" || hasCheer;
 public function getAnimationName():String return calls.length > 0 ? calls[calls.length - 1] : "idle";
 public function playAnim(name:String, force:Bool=false):Void { specialAnim=false; calls.push(name + (force ? "" : "-not-forced")); }
}
'''
    note = '''package objects;
class Note {
 public var noteType = "cheer";
 public var noAnimation = false;
 public var codenameLine = -1;
 public var gfNote = false;
 public var noteData = 0;
 public var animSuffix = "";
 public var isSustainNote = false;
 public var wasGoodHit = false;
 public var hitCausesMiss = false;
 public var hitHealth:Float = 0.023;
 public var missHealth:Float = 0.0475;
 public function new() {}
}
'''
    test = '''import objects.Character;
import objects.Note;
import backend.PSliceNoteAnimations;
class TestCheer {
 static var checks = 0;
 static function check(ok:Bool, label:String) { if (!ok) throw label; checks++; }
 static function cheer(c:Character, label:String) {
  check(c.calls.length == 1 && c.calls[0] == "cheer", label + " exact cheer only");
  check(c.holdTimer == 0 && c.heyTimer == 0 && c.specialAnim, label + " finish-driven lifecycle");
 }
 static function main() {
  var n = new Note(); var h = new Harness(); h.good(n); cheer(h.boyfriend, "player"); check(h.dad.calls.length == 0, "player actor");
  check(!n.wasGoodHit && !n.hitCausesMiss && n.hitHealth == 0.023 && n.missHealth == 0.0475 && n.noteType == "cheer", "helper preserves scoring fields and note kind");
  h = new Harness(); h.opponent(n); cheer(h.dad, "opponent"); check(h.boyfriend.calls.length == 0, "opponent actor");
  h = new Harness(); h.playOpponent = true; h.good(n); cheer(h.dad, "player opponent mode"); check(h.boyfriend.calls.length == 0, "opponent-mode player actor");
  h = new Harness(); h.playOpponent = true; h.opponent(n); cheer(h.boyfriend, "AI opponent mode"); check(h.dad.calls.length == 0, "opponent-mode AI actor");
  n.gfNote = true; h = new Harness(); h.good(n); cheer(h.gf, "GF player"); check(h.boyfriend.calls.length == 0, "GF player routing");
  h = new Harness(); h.opponent(n); cheer(h.gf, "GF AI"); check(h.dad.calls.length == 0, "GF AI routing");
  n.gfNote = false; h = new Harness(); h.gfHit(n); cheer(h.gf, "independent GF");
  n.noAnimation = true; h = new Harness(); h.good(n); h.opponent(n); h.gfHit(n); check(h.boyfriend.calls.length + h.dad.calls.length + h.gf.calls.length == 0, "noAnimation guard");
  n.noAnimation = false; h = new Harness(); h.boyfriend.hasCheer = false; h.good(n); check(h.boyfriend.calls.length == 1 && h.boyfriend.calls[0] == "singLEFT", "missing animation retains ordinary hit behavior");
  n.noteType = "Hey!"; h = new Harness(); h.good(n); check(h.boyfriend.getAnimationName() == "hey" && h.boyfriend.heyTimer == 0.6, "existing Hey is distinct");
  n.noteType = ""; h = new Harness(); h.good(n); check(h.boyfriend.getAnimationName() == "singLEFT", "ordinary note unchanged");
  n.noteType = "cheer"; var c = new Character(); check(!PSliceNoteAnimations.tryCheer(null,c) && !PSliceNoteAnimations.tryCheer(n,null), "null guards");
  n.codenameLine = 0; check(!PSliceNoteAnimations.tryCheer(n,c) && c.calls.length == 0, "Codename script ownership"); n.codenameLine = -1;
  h = new Harness(); c = new Character(); h.ghost(n,c); cheer(c, "lightning ghost");
  n.gfNote = true; h = new Harness(); c = new Character(); h.ghost(n,c); cheer(h.gfGhost, "GF ghost"); check(c.calls.length == 0, "GF ghost routing");
  n.gfNote = false; n.noAnimation = true; h = new Harness(); c = new Character(); h.ghost(n,c); check(c.calls.length == 0, "ghost noAnimation guard");
  Sys.println("PASS " + checks + " production cheer animation checks");
 }
}
'''
    with tempfile.TemporaryDirectory(prefix='serein-cheer-') as directory:
        work = Path(directory)
        (work / 'objects').mkdir()
        (work / 'backend').mkdir()
        shutil.copyfile(root / 'source/backend/PSliceNoteAnimations.hx', work / 'backend/PSliceNoteAnimations.hx')
        (work / 'objects/Character.hx').write_text(character)
        (work / 'objects/Note.hx').write_text(note)
        (work / 'Harness.hx').write_text(harness)
        (work / 'TestCheer.hx').write_text(test)
        # Copy the production helper unchanged to avoid unrelated global imports.
        # Only Note and Character are doubled; animation blocks above are exact.
        result = subprocess.run([args.haxe, '-cp', str(work),
                                 '--main', 'TestCheer', '--interp'], cwd=root, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=False)
        print(result.stdout, end='')
        if result.returncode:
            return result.returncode
    # Validate the actual supplied note marks and both characters' authored names.
    count = 0
    for path in sorted((root / 'assets/shared/data/spookeez-(pico-mix)').glob('*.json')):
        data = json.loads(path.read_text())
        data = data['song'] if isinstance(data.get('song'), dict) else data
        for section in data.get('notes', []):
            for values in section.get('sectionNotes', []):
                if len(values) < 4 or values[3] != 'cheer':
                    continue
                player = bool(section.get('mustHitSection')) != (values[1] > 3)
                actor = data['player1' if player else 'player2']
                character_data = json.loads((root / ('assets/shared/characters/' + actor + '.json')).read_text())
                assert any(a.get('anim') == 'cheer' for a in character_data['animations']), (path, actor)
                count += 1
    assert count == 5, count
    print('PASS 5 original cheer note marks resolve to an authored cheer animation')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

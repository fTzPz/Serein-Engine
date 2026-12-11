#!/usr/bin/env python3
"""Run the real main-menu input model without display or native libraries."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TEST = r"""import backend.ui.MainMenuModel;

class MenuTests {
 static var count = 0;
 static function check(value:Bool, message:String):Void {
  if (!value) throw message;
  count++;
 }

 static function main():Void {
  for (achievements in [false, true]) {
   var menu = new MainMenuModel(achievements, 0);
   check(menu.selected == 'story_mode', 'initial story selection');
   check(menu.entries.contains('achievements') == achievements, 'Achievements follows the build feature');
   check(menu.hit(105, 642) == 'editors', 'Editors is directly tappable at bottom left');
   check(menu.hit(1198, 650) == null, 'bottom right is not a button');
   check(menu.hit(85, 200) == 'story_mode', 'Story Mode is directly tappable');
   check(menu.hit(860, 202) == (achievements ? 'achievements' : null), 'Achievements hit area follows the build feature');
   check(menu.hit(640, 395) == null, 'Codename uses the visible Mods entry');
   check(menu.hit(-1, 100) == null && menu.hit(1280, 720) == null, 'outside-screen clicks ignored');
   check(!menu.select('missing') && menu.selected == 'story_mode', 'invalid selection rejected');

   menu.move('up');
   check(menu.selected == 'editors', 'up wraps from Story Mode to Editors');
   menu.move('down');
   check(menu.selected == 'story_mode', 'down wraps from Editors to Story Mode');
   menu.move('right');
   check(menu.selected == (achievements ? 'achievements' : 'credits'), 'right enters available right column');
   menu.select('freeplay');
   menu.move('right');
   check(menu.selected == 'credits', 'Freeplay and Credits align');
   menu.move('down');
   check(menu.selected == 'mods', 'Mods is reachable from the right column');
   menu.move('left');
   check(menu.selected == 'options', 'Mods and Options align');
   menu.move('up');
   check(menu.selected == 'freeplay', 'up from Options stays in the left column');

   var legacy = ['story_mode', 'freeplay', 'mods', 'mods', 'editors', 'options', 'credits'];
   for (i in 0...legacy.length)
    check(new MainMenuModel(achievements, i).selected == legacy[i], 'legacy selection indices kept');
   check(new MainMenuModel(achievements, 3).selectionIndex() == 2, 'old Codename selection migrates to Mods');
   check(new MainMenuModel(achievements, 7).selected == (achievements ? 'achievements' : 'story_mode'), 'saved achievements selection');
   check(new MainMenuModel(achievements, 100).selected == 'story_mode', 'out-of-range index defaults to Story Mode');
   check(new MainMenuModel(achievements, -1).selected == 'story_mode', 'negative index defaults to Story Mode');

   for (name in menu.entries) {
    var box = MainMenuModel.bounds(name);
    check(box.x >= 0 && box.y >= 0 && box.x + box.width <= 1280 && box.y + box.height <= 720, 'button fits game canvas');
    check(menu.hit(box.x + box.width / 2, box.y + box.height / 2) == name, 'pointer identifies button');
    check(menu.hit(box.x + box.width, box.y + box.height / 2) != name, 'right edge is excluded');
    for (other in menu.entries) if (name < other) {
     var b = MainMenuModel.bounds(other);
     check(box.x + box.width <= b.x || b.x + b.width <= box.x || box.y + box.height <= b.y || b.y + b.height <= box.y, 'hit areas do not overlap');
    }
   }

   for (start in menu.entries) {
    var reachable = new Map<String, Bool>();
    var queue = [start];
    while (queue.length > 0) {
     var current = queue.pop();
     if (reachable.exists(current)) continue;
     reachable[current] = true;
     for (direction in ['up', 'down', 'left', 'right']) {
      menu.select(current);
      if (menu.move(direction)) queue.push(menu.selected);
     }
    }
    check([for (name in reachable.keys()) name].length == menu.entries.length, 'all buttons are reachable from ' + start);
   }
  }
  Sys.println('PASS: ' + count + ' main-menu navigation, pointer, feature and layout checks');
 }
}
"""

if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="psych-menu106-") as folder:
        folder = Path(folder)
        dest = folder / "backend/ui"
        dest.mkdir(parents=True)
        shutil.copy2(ROOT / "source/backend/ui/MainMenuModel.hx", dest / "MainMenuModel.hx")
        (folder / "MenuTests.hx").write_text(TEST)
        subprocess.run(["haxe", "-cp", str(folder), "-main", "MenuTests", "--interp"], check=True)

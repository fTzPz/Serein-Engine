#!/usr/bin/env python3
"""Exercise Codename's XML settings with real Haxe code and independent save data."""
from pathlib import Path
import shutil, subprocess, tempfile, sys

ROOT=Path(__file__).resolve().parents[1]
CODE=r'''
import backend.codename.CodenameOptionTree as Tree;
class OptionTests {
 static var checks=0;
 static function check(value:Bool,message:String):Void {if(!value) throw message;checks++;}
 static function main():Void {
  var save:Dynamic={first:false,second:true,volume:0.05,mode:"high",color:1};
  var xml=Xml.parse('<options><menu name="Mod" desc="Mod settings"><checkbox name="First" id="first"/><checkbox name="Second" id="second"/><slider name="Volume" id="volume" min="0.05" max="0.95" step="0.1"/><choice name="Mode" id="mode"><choice value="low" name="Low"/><choice value="high" name="High"/></choice><radio name="Blue" id="color" value="2"/><checkbox name="Default" id="flag" default="true"/><separator/><number name="Bad" min="0" max="1"/><choice name="Empty" id="empty"/></menu></options>').firstElement();
  var root=Tree.parse(xml,save);check(root.length==1,"nested menu loaded");
  var rows=root[0].menu.entries;check(rows.length==7,"invalid and empty controls skipped");
  check(save.flag==true,"XML default initialized");
  rows[0].change(1);check(save.first==true && save.second==true,"first checkbox has its own saved field");
  rows[1].change(-1);check(save.first==true && save.second==false,"second checkbox has its own saved field");
  rows[2].change(1);check(Math.abs(save.volume-0.15)<0.00001,"fractional step anchored at minimum");
  for(i in 0...30) rows[2].change(1);
  check(Math.abs(save.volume-0.95)<0.00001,"upper bound respected");
  for(i in 0...30) rows[2].change(-1);
  check(Math.abs(save.volume-0.05)<0.00001,"lower bound respected");
  check(rows[3].valueLabel()=="High","choice label from saved value");
  rows[3].change(1);check(save.mode=="low","choice wraps");
  rows[3].change(-1);check(save.mode=="high","choice wraps backwards");
  check(!rows[4].checked(),"unselected radio");
  rows[4].change(1);check(save.color==2 && rows[4].checked(),"radio stores typed numeric value");
  rows[0].locked=()->true;
  check(!rows[0].change(1) && save.first==true,"locked preset values cannot be changed");
  var second=Tree.parse(xml,save);
  check(second[0].menu.entries[1].checked()==false,"reopened menu reads saved state");
  check(second[0].menu.entries[3].valueLabel()=="High","reopened menu retains choice");
  check(!rows[6].change(1),"separator does not modify save data");
  for(path in Sys.args()) {
   var data:Dynamic={};
   var custom=Tree.parseDocument(Xml.parse(sys.io.File.getContent(path)),data);
   if(path.indexOf('Hotfix')>=0) {
    check(custom.length==1 && custom[0].menu.entries.length==6,"Hotfix nested menus and all four checkboxes loaded");
    var localization=custom[0].menu.entries[0].menu.entries[0];
    check(localization.values.length==3,"Hotfix retains its three language choices");
    localization.change(1);custom[0].menu.entries[2].change(1);
    check(data.language=="espanol" && data.iridaFPS==true,"Hotfix settings write language and FPS fields used by its scripts");
    check(custom[0].menu.entries[1].menu.entries.length==4,"Hotfix retains all four shader toggles");
   } else {
    check(custom.length==4,"Collection preserves its menu and three sibling controls");
    check(custom[0].menu.entries.length==5,"all five Collection menu controls loaded");
    custom[0].menu.entries[0].change(1);custom[1].change(1);
    check(data.iridaTimer==true && data.yesrtx==true,"actual Collection controls write the fields used by its scripts");
   }
  }
  Sys.println("PASS: "+checks+" Codename XML option/persistence checks");
 }
}
'''
with tempfile.TemporaryDirectory(prefix="codename-options-") as directory:
 dest=Path(directory)
 p=dest/"backend/codename";p.mkdir(parents=True)
 shutil.copy2(ROOT/"source/backend/codename/CodenameOptionTree.hx",p)
 (dest/"OptionTests.hx").write_text(CODE)
 subprocess.run(["haxe","-cp",str(dest),"--run","OptionTests",*sys.argv[1:]],check=True,cwd=dest)


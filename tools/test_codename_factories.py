#!/usr/bin/env python3
"""Exercise native Script factories, parent binding and return values."""
from pathlib import Path
import shutil,subprocess,tempfile
from test_codename_architecture import FILES as DOUBLES
ROOT=Path(__file__).resolve().parents[1]
FILES=dict(DOUBLES)
# One helper on case-sensitive hosts. This fixture intentionally tests .HXC.
FILES.pop('mod/data/helper.hxc')
FILES['mod/data/helper.HXC']='function new() this.ready=true;function sum(a,b) return a+b;'
FILES['FactoryTests.hx']='''import backend.codename.CodenameScripting as S;
import backend.codename.CodenameModAssets as A;
class FactoryTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;checks++;}
 static function main() {
  A.mount(Sys.args()[0]);var parent:Dynamic={ready:false};
  var child=S.create("data/helper");check(!child.loaded && !parent.ready,"Script.create waits for load");
  child.setParent(parent);child.load();check(child.loaded && parent.ready,"Script.setParent and new run on load");
  check(child.callNative("sum",[3,5]).returnValue==8,"direct native function call");
  var caller=S.fromString('var result=child.call("sum",[3,5]);var missing=child.call("absent");',"virtual.hxs");
  check(!caller.loaded,"Script.fromString waits for load without a physical file");
  caller.set("child",child);caller.load();
  check(caller.get("result")==8,"script-to-script call returns the function value");
  check(caller.get("missing")==null,"absent callback returns null");
  var packed=S.fromString("Event.hxc________PACKSEP________var number=42;________PACKSEP________{}","virtual.pack");
  packed.load();check(packed.get("number")==42 && packed.fileName=="Event.hxc","packed source factory");
  check(S.scriptExtensions.contains("hxc") && S.scriptExtensions.contains("pack"),"native supported-language list");
  var extensions=S.scriptExtensions;extensions.push("fake");check(!S.scriptExtensions.contains("fake"),"language list cannot corrupt the resolver");
  var second=S.create(child.filePath);second.setParent({ready:false});second.load();check(second.loaded,"already resolved script path");
  var rejected=false;try S.create("data/missing") catch(e:Dynamic) rejected=true;check(rejected,"missing imported script reported");
  child.destroy();caller.destroy();packed.destroy();second.destroy();A.clear();
  Sys.println("PASS: "+checks+" native Codename Script factory checks");
 }
}
'''
with tempfile.TemporaryDirectory(prefix='codename-factory-') as tmp:
 dest=Path(tmp)
 for name,value in FILES.items():
  p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(value)
 for name in ['CodenameScript','CodenameSpriteTools','CodenameScriptSource','CodenameScriptPack','CodenameScripting',
              'CodenameModAssets','CodenameModLayout','CodenameModState','CodenameStage','CodenameData']:
  shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',dest/'backend/codename'/f'{name}.hx')
 subprocess.run(['haxe','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'-D','HSCRIPT_ALLOWED',
                 '--run','FactoryTests',str(dest/'mod')],cwd=dest,check=True)

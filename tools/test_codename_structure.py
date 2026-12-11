#!/usr/bin/env python3
"""Run real overlay/catalog lookup, native .pack parsing and event propagation."""
from pathlib import Path
import shutil
import subprocess
import tempfile
from test_codename_architecture import FILES as ARCHITECTURE

ROOT = Path(__file__).resolve().parents[1]
SEP = '________PACKSEP________'
FILES = {name: value for name, value in ARCHITECTURE.items() if name != 'ArchitectureTests.hx'}
FILES.update({
    'codename_addons/Plain/data/global/LIB_Plain.hx': 'throw "shared addon must be replaced by local copy";',
    'codename_addons/Disabled/images/disabled.txt': 'shared addon',
    'mod/addons/Disabled/disabled': '',
    'mod/songs/base/charts/normal.json': '{}',
    'mod/songs/base/charts/hard.json': '{}',
    'mod/songs/base/meta.json': '{"displayName":"Base","difficulties":["HARD","hard","normal"]}',
    'mod/addons/Plain/songs/base/charts/erect.json': '{}',
    'mod/addons/Plain/songs/base/meta.json': '{"displayName":"Overlay","difficulties":["erect","normal","hard","erect"]}',
    'mod/addons/Plain/songs/addon song/charts/normal.JSON': '{}',
    'mod/addons/Plain/songs/addon song/charts/events.JSON': '{}',
    'mod/addons/Plain/songs/only-events/charts/EVENTS.json': '{}',
    'mod/addons/Plain/songs/only-events/charts/META.json': '{}',
    'mod/data/upper.HXS': 'var uppercaseLoaded=true;',
    'mod/data/native.pack': 'Event.hxc' + SEP + 'var packedValue=37;var sourceName=__script__.fileName;var updates=0;function update(elapsed) {updates++;disableScript();}' + SEP + '{"params":[]}' + SEP + 'encoded-icon',
    'mod/data/unsupported.pack': 'event.lua' + SEP + 'return true',
    'mod/data/standalone.hscript': 'var playerHits=0;var generalHits=0;function onPlayerHit(e) {playerHits++;e.preventDefault();}function onNoteHit(e) generalHits++;',
    'mod/source/test/PackedHelper.pack': 'PackedHelper.hxs' + SEP + '#if MOD_SUPPORT\nclass PackedHelper {function new() {} function read() return 42;}\n#else\nthrow "import lost preprocessor defines";\n#end' + SEP + '{}',
    'mod/songs/test/scripts/00-stop.hx': 'static var hitAfterStop=0;function onPlayerHit(e) {if(e.noteType=="StopFixture") e.preventDefault();}function onNoteHit(e) {if(e.noteType=="StopFixture") hitAfterStop++;}',
    'mod/songs/test/scripts/04-structure.hxs': '#if CODENAME_ENGINE\nvar codenameBranch=true;\n#else\nthrow "Codename branch disabled";\n#end\nimport test.PackedHelper as Helper;var importedValue=new Helper().read();',
    'mod/data/characters/duet.hscript': 'static var forwardedEvents=0;function onEvent(e) {if(e.name=="ForwardFixture") {forwardedEvents++;if(e.params[0]=="stop") e.preventDefault();else if(e.params[0]=="cancel") e.cancel();}}',
    'StructureTests.hx': r'''import backend.codename.CodenameModAssets as A;
import backend.codename.CodenameModCatalog;
import backend.codename.CodenameScriptSource;
import backend.codename.CodenameScript;
import backend.codename.CodenameScript.CodenameEvent;
import backend.codename.CodenameScripting as S;
import backend.codename.CodenameCompat as C;
import backend.codename.CodenameBindings as B;
using StringTools;
class StructureTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  var root=Sys.args()[0];C.activeRoot=root;A.mount(root);
  check(A.roots.filter(path->path.endsWith("/Plain")).length==1,"local addon replaces shared addon once");
  check(A.find("images/disabled.txt")==null,"disabled local addon masks shared copy");
  check(A.script("songs/test/scripts/shadow.hx").endsWith("/Plain/songs/test/scripts/shadow.hxc"),"explicit extension cannot bypass addon priority");
  check(A.script("data/upper").endsWith(".HXS"),"uppercase script extension resolves on Linux");
  check(A.scripts("data").contains(A.script("data/upper")),"discovery retains real uppercase filename");
  var layers=A.roots.join(";");var songs=CodenameModCatalog.songs(root);
  check(A.roots.join(";")==layers && S.globals==null,"catalog has no mount or script execution side effects");
  var base=songs.filter(song->song.folder=="base")[0];
  check(base.name=="Overlay","catalog uses overlaid metadata");
  check(base.difficulties.join(",")=="erect,normal,hard","overlaid charts retain metadata order without duplicates");
  check(songs.filter(song->song.folder=="addon song")[0].difficulties.join(",")=="normal","addon-only song and uppercase JSON discovered");
  check(songs.filter(song->song.folder=="only-events").length==0,"events and meta are not selectable charts");
  var old=CodenameScriptSource.read(A.script("data/isolation"));
  check(old.code.indexOf("publicAbsent")>=0 && old.name=="isolation.hx","ordinary HScript unchanged");
  var source=CodenameScriptSource.read(A.script("data/native"));
  check(source.name=="Event.hxc" && source.origin.endsWith("#Event.hxc"),"packed source name preserved");
  check(source.code.indexOf("encoded-icon")<0 && source.code.indexOf("params")<0,"packed metadata and icon not parsed as HScript");
  var unsupported=false;try CodenameScriptSource.read(A.script("data/unsupported")) catch(e:Dynamic) unsupported=true;
  check(unsupported,"unsupported packed Lua reported explicitly");
  S.mount(root);var game=new PlayState();PlayState.instance=game;FlxG.state=game;
  var packed=new CodenameScript(A.script("data/native"),game);
  check(packed.get("packedValue")==37 && packed.get("sourceName")=="Event.hxc","native packed HScript executes");
  check(packed.extension=="hxc" && packed.path.endsWith("native.pack"),"script language and physical path remain distinct");
  packed.callNative("update",[0.1]);packed.callNative("update",[0.1]);
  check(packed.get("updates")==1 && !packed.active,"disableScript prevents subsequent callbacks");
  var standalone=new CodenameScript(A.script("data/standalone"),game);
  check(standalone.call("goodNoteHitPre",[new objects.Note()]).returnValue==psychlua.LuaUtils.Function_Stop,"standalone bridge cancels native hit");
  check(standalone.get("playerHits")==1 && standalone.get("generalHits")==0,"standalone bridge also skips onNoteHit after preventDefault");
  S.beginGameplay(game);
  check(S.gameplay.get("codenameBranch")==true,"Codename conditional branch runs");
  check(S.gameplay.get("importedValue")==42,"packed class import inherits preprocessor definitions");
  var note=new objects.Note();note.noteType="StopFixture";
  check(S.dispatch("goodNoteHitPre",[note])==psychlua.LuaUtils.Function_Stop,"preventDefault cancels underlying hit");
  check(S.staticVariables.get("hitAfterStop")==0 && note.hitHealth==0.023 && !note.noAnimation,"stopped hit does not call general or later handlers");
  var event=new CodenameEvent();event.event={name:"ForwardFixture",params:["continue"]};S.event("onEvent",event);
  check(S.staticVariables.get("forwardedEvents")==2,"chart events reach both character owners");
  S.staticVariables.set("forwardedEvents",0);event=new CodenameEvent();event.event={name:"ForwardFixture",params:["cancel"]};S.event("onEvent",event);
  check(event.cancelled && S.staticVariables.get("forwardedEvents")==2,"cancel still lets following owners observe event");
  S.staticVariables.set("forwardedEvents",0);event=new CodenameEvent();event.event={name:"ForwardFixture",params:["stop"]};S.event("onEvent",event);
  check(event.cancelled && !event.continueCalls && S.staticVariables.get("forwardedEvents")==1,"preventDefault stops following character owner");
  check(B.errors.length==0,"supported structure fixture has no script errors");
  standalone.destroy();packed.destroy();S.unmount();
  Sys.println("PASS: "+count+" actual Codename structure regression checks");
 }
}''',
})

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='psych-codename-structure-') as temporary:
        dest = Path(temporary)
        for name, value in FILES.items():
            file = dest / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(value)
        for name in ['CodenameScript', 'CodenameSpriteTools', 'CodenameScriptSource', 'CodenameScriptPack', 'CodenameScripting',
                     'CodenameModAssets','CodenameModLayout', 'CodenameModCatalog', 'CodenameModState', 'CodenameStage', 'CodenameData']:
            shutil.copy2(ROOT / 'source/backend/codename' / (name + '.hx'), dest / 'backend/codename' / (name + '.hx'))
        subprocess.run(['haxe', '-cp', str(ROOT / 'vendor/hscript-improved'), '-cp', str(dest),
                        '-D', 'HSCRIPT_ALLOWED', '-D', 'hscriptPos', '--run', 'StructureTests', str(dest / 'mod')],
                       cwd=dest, check=True)

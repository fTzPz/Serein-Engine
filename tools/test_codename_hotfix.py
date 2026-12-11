#!/usr/bin/env python3
"""Run native import resolution and release gating with the production interpreter.
Display/editor classes are doubles. An optional argument loads the unchanged
Shucks debugTools.hx; constructor failures must also reach the pack's errors.
"""
from pathlib import Path
import shutil,subprocess,tempfile,sys
from test_codename_architecture import FILES as DOUBLES
ROOT=Path(__file__).resolve().parents[1]
import re
bindings=(ROOT/'source/backend/codename/CodenameBindings.hx').read_text()
ALIAS=bindings[bindings.index(' public static function importAlias'):bindings.index('\n public static function report')]
VALUES={key:re.search("'"+key+"'=>\\s*([^,\\n]+)",bindings).group(1) for key in ['OptionsMenu','Charter','CharacterEditor','EditorPicker']}

if __name__=='__main__':
 with tempfile.TemporaryDirectory(prefix='codename-hotfix-') as tmp:
  dest=Path(tmp)
  files={k:v for k,v in DOUBLES.items() if not k.startswith('mod/') and k!='ArchitectureTests.hx'}
  files['backend/codename/CodenameBindings.hx']='''package backend.codename;
import backend.codename.CodenameScript.CodenameEvent;
class CodenameBindings {
 public static var errors:Array<String>=[];
 static var defaults:Map<String,Dynamic>=[];
 public static function currentState():Dynamic return FlxG.state;
 public static function currentGame():PlayState return PlayState.instance;
 public static function prepare(script:CodenameScript):Void {
  defaults=["PlayState"=>PlayState,"Charter"=>CHARTER,"CharacterEditor"=>CHARACTER,"OptionsMenu"=>OPTIONS,"EditorPicker"=>PICKER,
  "FlxTextAlign"=>{LEFT:"left",CENTER:"center",RIGHT:"right"},"FlxTextBorderStyle"=>{OUTLINE:1}];
  for(k=>v in defaults) script.set(k,v);
 }
 public static function report(path:String,call:String,error:Dynamic):Void errors.push(path+"/"+call+": "+Std.string(error));
'''.replace('CHARTER',VALUES['Charter']).replace('CHARACTER',VALUES['CharacterEditor']).replace('OPTIONS',VALUES['OptionsMenu']).replace('PICKER',VALUES['EditorPicker'])+ALIAS+'\n}'
  files['backend/codename/CodenameEditorStates.hx']='package backend.codename;class CodenameCharter {public function new() {} }'
  files['states/editors/CharacterEditorState.hx']='package states.editors;class CharacterEditorState {public function new() {} }'
  files['options/CodenameSettingsState.hx']='package options;class CodenameSettingsState {public var nativeSettings=true;public function new() {} }'
  files['options/OptionsState.hx']='package options;class OptionsState {public var nativeSettings=false;public function new() {} }'
  files['mod/debugTools.hx']=Path(sys.argv[1]).read_text() if len(sys.argv)>1 else '''import funkin.game.PlayState;
import funkin.editors.charter.Charter;import funkin.editors.character.CharacterEditor;
import flixel.text.FlxTextAlign;import flixel.text.FlxTextBorderStyle;
static var curBotplay:Bool=false;public var botplayTxt:FlxText;
function update() {if(!startingSong) player.cpu=true;}
if(release) disableScript();'''
  files['mod/settings.hx']='import funkin.options.OptionsMenu;import funkin.editors.EditorPicker;var menu=new OptionsMenu();var picker=new EditorPicker();'
  files['mod/fail.hx']='function new() {throw "actual constructor failure";}'
  files['HotfixTests.hx']='''import backend.codename.CodenameScript;import backend.codename.CodenameScriptPack;
import backend.codename.CodenameModAssets as A;import backend.codename.CodenameBindings as B;
class HotfixTests {static function main() {
 A.mount(Sys.args()[0]);var pack=new CodenameScriptPack("Hotfix");
 var debug=pack.loadFile(A.find("debugTools.hx"));
 if(debug==null || !debug.loaded || debug.active || debug.get("release")!=true || B.errors.length!=0) throw "native debug imports or release guard failed";
 var settings=pack.loadFile(A.find("settings.hx"));
 if(settings==null || settings.get("menu").nativeSettings!=true) throw "native OptionsMenu opened wrong settings";
 if(!Std.isOfType(settings.get("picker"),flixel.FlxSubState)) throw "EditorPicker must open as substate";
 var failed=pack.loadFile(A.find("fail.hx"));
 if(failed!=null || pack.errors.length!=1 || pack.errors[0].indexOf("constructor failed")<0) throw "constructor error was silently ignored";
 pack.destroy();Sys.println("PASS: actual Codename imports, release gating, native settings route and constructor error propagation");
} }'''
  for name,value in files.items():
   p=dest/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(value)
  for name in ['CodenameScript','CodenameSpriteTools','CodenameScriptSource','CodenameScriptPack','CodenameScripting','CodenameModAssets','CodenameModLayout','CodenameModState','CodenameStage','CodenameData']:
   shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',dest/'backend/codename')
  subprocess.run(['haxe','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'-D','HSCRIPT_ALLOWED','--run','HotfixTests',str(dest/'mod')],cwd=dest,check=True)

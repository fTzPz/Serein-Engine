#!/usr/bin/env python3
"""Exercise the production PlayState 3D loading and Lua entry points without a GPU.

The loader/error/unload methods and automatic-load statement are extracted intact
from PlayState. SceneDefinition, SceneModelCatalog, SceneLuaBridge and the asset
resolver are the real production classes. Only asset storage, the renderer,
preferences and script/debug sinks are adapters. No gameplay or device rendering
is asserted, and the production files are not modified.
"""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = [
    'backend/serein3d/SceneDefinition.hx',
    'backend/serein3d/SceneModelCatalog.hx',
    'backend/serein3d/SceneLuaBridge.hx',
    'backend/AssetResolver.hx',
    'backend/AssetFile.hx',
]

ADAPTERS = {
    'import.hx': '''import backend.ClientPrefs;
import flixel.util.FlxColor;
using StringTools;
''',
    'backend/ClientPrefs.hx': '''package backend;
class ClientPrefs {
 public static var data:{scene3dEnabled:Bool,scene3dModel:String}={scene3dEnabled:true,scene3dModel:''};
}''',
    'backend/Mods.hx': '''package backend;
class Mods {
 public static var currentModDirectory:String='';
 public static function getGlobalMods():Array<String> return [];
}''',
    'backend/Paths.hx': '''package backend;
import openfl.utils.AssetType;
class Paths {
 public static var currentLevel:String='shared';
 public static var textReads:Int=0;
 public static var existenceChecks:Int=0;
 public static var pathResolutions:Int=0;
 public static var readFailure:Null<String>=null;
 public static var lastTextPath:String='';
 public static function clearAccesses():Void {textReads=0;existenceChecks=0;pathResolutions=0;lastTextPath='';readFailure=null;}
 public static function mods(key:String=''):String return 'mods/'+key;
 public static function modFolders(key:String):String return mods(key);
 public static function getSharedPath(key:String=''):String return 'assets/shared/'+key;
 public static function getFolderPath(key:String,folder:String):String return 'assets/'+folder+'/'+key;
 public static function getPath(key:String,?type:AssetType=TEXT,?library:String):String {
  pathResolutions++;
  return AssetResolver.resolvePath(key,type,library);
 }
 public static function fileExists(key:String,type:AssetType):Bool {
  existenceChecks++;
  return openfl.utils.Assets.exists(getPath(key,type),type);
 }
 public static function getTextFromFile(key:String):String {
  textReads++;lastTextPath=key;
  if(readFailure!=null) throw readFailure;
  return openfl.utils.Assets.getText(getPath(key,TEXT));
 }
}''',
    'openfl/utils/AssetType.hx': '''package openfl.utils;
enum abstract AssetType(String) from String to String {var TEXT='TEXT';var BINARY='BINARY';}
''',
    'openfl/utils/Assets.hx': '''package openfl.utils;
class Assets {
 public static var values:Map<String,String>=[];
 public static function exists(path:String,?type:AssetType):Bool return values.exists(path);
 public static function list(?type:AssetType):Array<String> return [for(path in values.keys()) path];
 public static function getText(path:String):String {
  if(!values.exists(path)) throw 'Missing fixture asset: '+path;
  return values.get(path);
 }
}''',
    'flixel/util/FlxColor.hx': '''package flixel.util;
class FlxColor {public static inline var RED:Int=0xFFFF0000;}
''',
    'backend/serein3d/Scene3DRuntime.hx': '''package backend.serein3d;
class Scene3DRuntime {
 public static var allocations:Int=0;
 public static var failNext:Bool=false;
 public static var lifecycle:Array<String>=[];
 public var definition:Dynamic;
 public var camera:Dynamic;
 public var disposed:Int=0;
 public var ready:Bool=true;
 public var onError:String->Void;
 public var onModelLoaded:String->Void;
 public var added:Array<Dynamic>=[];
 public function new(definition:Dynamic,camera:Dynamic) {
  allocations++;lifecycle.push('allocate');
  if(failNext) {failNext=false;throw 'fixture renderer allocation failed';}
  this.definition=definition;this.camera=camera;
 }
 public function dispose():Void {disposed++;lifecycle.push('dispose');}
 public function addObject(value:Dynamic):Void added.push(value);
 public function setProperty(id:String,property:String,value:Float):Bool return true;
 public function getProperty(id:String,property:String):Dynamic return null;
 public function setCamera(position:Array<Float>,target:Array<Float>):Void {}
 public function setParent(id:String,parent:String):Void {}
 public function setVisible(id:String,visible:Bool):Bool return true;
 public function playAnimation(id:String,animation:String):Bool return true;
 public function modelState(id:String):String return 'fixture-model-state';
 public function animationNames(id:String):Array<String> return ['fixture-animation'];
}''',
    'psychlua/FunkinLua.hx': '''package psychlua;
class FunkinLua {
 public var values:Map<String,Dynamic>=[];
 public var callbacks:Map<String,Dynamic>=[];
 public static var messages:Array<String>=[];
 public function new() {}
 public function set(name:String,value:Dynamic):Void values.set(name,value);
 public function addLocalCallback(name:String,callback:Dynamic):Void callbacks.set(name,callback);
 public function invoke(name:String,args:Array<Dynamic>):Dynamic return Reflect.callMethod(null,callbacks.get(name),args);
 public static function luaTrace(message:String,forced:Bool,deprecated:Bool,color:Int):Void messages.push(message);
}''',
}

PLAY_STATE = '''package states;
import backend.ClientPrefs;
import backend.Paths;
import flixel.util.FlxColor;
import openfl.utils.AssetType;
class PlayState {
 public var scene3D:backend.serein3d.Scene3DRuntime=null;
 public var last3DError:String='';
 public var camGame:Dynamic={camera:'fixture'};
 public var curStage:String='integration';
 public var scriptCalls:Array<{name:String,args:Array<Dynamic>}>=[];
 public var debugCalls:Array<{text:String,color:Int}>=[];
 public function new() {}
 public function callOnScripts(name:String,args:Array<Dynamic>):Void scriptCalls.push({name:name,args:args});
 public function addTextToDebug(text:String,color:Int):Void debugCalls.push({text:text,color:color});
 public function automaticLoadFixture():Void {
__AUTOMATIC_LOAD__
 }
__PRODUCTION_METHODS__
}
'''

HARNESS = r'''import backend.ClientPrefs;
import backend.Paths;
import backend.serein3d.Scene3DRuntime;
import backend.serein3d.SceneLuaBridge;
import openfl.utils.Assets;
import psychlua.FunkinLua;
import states.PlayState;
class SceneGraphicsIntegration {
 static var checks:Int=0;
 static var failures:Array<String>=[];
 static var selected='models3d/selected.obj';
 static function check(ok:Bool,message:String):Void {checks++;if(!ok)failures.push(message);}
 static function sceneText():String return haxe.Json.stringify({version:1,objects:[
  {id:'selected',type:'model',path:'models3d/authored.obj',useSelectedModel:true},
  {id:'fixed',type:'model',path:'models3d/fixed.obj'},
  {id:'cube',type:'cube'}
 ]});
 static function reset():PlayState {
  ClientPrefs.data.scene3dEnabled=true;ClientPrefs.data.scene3dModel=selected;
  Paths.clearAccesses();Assets.values=[];FunkinLua.messages=[];
  Assets.values.set('assets/shared/'+selected,'model bytes are not decoded by this test');
  Assets.values.set('assets/shared/stages3d/integration.json',sceneText());
  Scene3DRuntime.allocations=0;Scene3DRuntime.failNext=false;Scene3DRuntime.lifecycle=[];
  return new PlayState();
 }
 static function noAccess():Bool return Paths.textReads==0 && Paths.existenceChecks==0 && Paths.pathResolutions==0;
 static function errors(game:PlayState):Int return game.scriptCalls.filter(call->call.name=='on3DError').length;
 static function main():Void {
  var game=reset();ClientPrefs.data.scene3dEnabled=false;
  game.automaticLoadFixture();
  check(noAccess() && Scene3DRuntime.allocations==0,'disabled automatic loading does not inspect scene/model assets or allocate a renderer');
  check(game.last3DError=='' && game.debugCalls.length==0 && errors(game)==0,'disabled automatic loading stays silent');
  check(!game.load3DScene('../invalid'),'disabled explicit load returns false before relative-path validation');
  check(noAccess() && Scene3DRuntime.allocations==0,'disabled explicit load does not access files or allocate');
  check(game.last3DError.indexOf('disabled')>=0 && game.debugCalls.length==0 && errors(game)==0,'disabled load gives a reason without treating preference as a parser/GPU error');
  check(!game.create3DSceneFromJSON('{ invalid JSON'),'disabled JSON loading returns false before parsing');
  check(noAccess() && Scene3DRuntime.allocations==0 && errors(game)==0,'disabled JSON loading performs no asset access, allocation, or error callback');
  check(game.last3DError.indexOf('disabled')>=0,'malformed disabled JSON cannot replace the disabled reason with a parse error');

  game=reset();check(game.create3DSceneFromJSON(sceneText()),'enabled valid JSON creates a scene');
  var first=game.scene3D;
  check(Scene3DRuntime.allocations==1 && first!=null && first.camera==game.camGame,'one renderer receives the actual gameplay camera');
  check(first.definition.objects[0].path==selected,'production catalog selection reaches the renderer for opted-in models');
  check(first.definition.objects[1].path=='models3d/fixed.obj','authored model path remains intact without opt-in');
  check(first.definition.objects[2].type=='cube' && first.definition.objects[2].useSelectedModel==false,'primitive objects retain their authored type and opt-out default');
  check(first.definition.camera.fov==60 && first.definition.objects[0].position[0]==0,'real scene validation supplies normalized camera and object defaults before allocation');
  check(game.last3DError=='' && errors(game)==0,'successful load clears the error without a spurious failure callback');
  first.onModelLoaded('selected');
  check(game.scriptCalls.length==1 && game.scriptCalls[0].name=='on3DModelLoaded' && game.scriptCalls[0].args[0]=='selected','runtime model-loaded callback is forwarded to scripts');
  first.onError('fixture asynchronous model failure');
  check(game.last3DError=='fixture asynchronous model failure' && errors(game)==1,'runtime errors update last3DError and notify scripts');
  check(game.debugCalls.length==1 && game.debugCalls[0].text=='3D: fixture asynchronous model failure' && game.debugCalls[0].color==flixel.util.FlxColor.RED,'runtime errors reach the red gameplay debug sink');

  Scene3DRuntime.lifecycle=[];
  check(game.create3DSceneFromJSON(sceneText()),'a valid replacement scene loads');
  check(first.disposed==1 && game.scene3D!=first && Scene3DRuntime.lifecycle.join(',')=='dispose,allocate','replacement disposes the old renderer once before allocating the new one');
  check(game.last3DError=='','successful replacement clears the prior runtime error');
  first=game.scene3D;var allocations=Scene3DRuntime.allocations;var errorCount=errors(game);
  check(!game.create3DSceneFromJSON('{ broken'),'enabled malformed JSON fails');
  check(game.scene3D==first && first.disposed==0 && Scene3DRuntime.allocations==allocations,'parser rejection preserves the existing renderer and performs no allocation');
  check(errors(game)==errorCount+1 && game.last3DError!='','parser rejection reports one actual error');
  check(!game.create3DSceneFromJSON('{"version":1,"objects":[{"id":"model","type":"model","path":"models3d/authored.obj","useSelectedModel":"true"}]}'),'non-boolean selection opt-in is rejected before renderer creation');
  check(!game.create3DSceneFromJSON('{"version":1,"objects":[{"id":"box","type":"cube","useSelectedModel":true}]}'),'selection opt-in on a primitive is rejected before renderer creation');
  check(game.scene3D==first && first.disposed==0 && Scene3DRuntime.allocations==allocations,'schema rejection does not discard the valid current scene');

  ClientPrefs.data.scene3dEnabled=false;Paths.clearAccesses();errorCount=errors(game);
  check(!game.load3DScene('../disabled'),'disabling then explicitly loading refuses the request');
  check(first.disposed==1 && game.scene3D==null && noAccess(),'disabled explicit load unloads the previous renderer without reading or resolving assets');
  check(Scene3DRuntime.allocations==allocations && errors(game)==errorCount,'disabled unload creates no renderer and emits no failure callback');
  game.unload3DScene();check(first.disposed==1,'unloading an already empty scene is idempotent');
  ClientPrefs.data.scene3dEnabled=true;check(game.create3DSceneFromJSON(sceneText()),'3D can be enabled again after an explicit disabled load');
  first=game.scene3D;ClientPrefs.data.scene3dEnabled=false;Paths.clearAccesses();
  check(!game.create3DSceneFromJSON('invalid') && first.disposed==1 && game.scene3D==null && noAccess(),'disabled JSON entry point also releases an old renderer before returning');

  game=reset();check(game.load3DScene('integration.json'),'enabled file entry point accepts an existing json suffix');
  check(Paths.textReads==1 && Paths.lastTextPath=='stages3d/integration.json','file entry point resolves one stages3d file without doubling the suffix');
  check(game.scene3D.definition.objects[0].path==selected,'file entry point uses the same real selection pipeline as direct JSON');
  first=game.scene3D;Paths.clearAccesses();game.automaticLoadFixture();
  check(noAccess() && game.scene3D==first,'automatic loading does not reopen or probe an already active scene');
  Paths.clearAccesses();errorCount=errors(game);
  check(!game.load3DScene('../outside') && Paths.textReads==0 && errors(game)==errorCount+1,'enabled invalid relative path is rejected and reported before file reads');
  Paths.readFailure='fixture scene read failure';errorCount=errors(game);
  check(!game.load3DScene('integration') && game.last3DError=='fixture scene read failure' && errors(game)==errorCount+1,'file read failures are reported through the production error path');
  check(game.scene3D==first && first.disposed==0,'file read failure preserves the previous renderer');

  game=reset();game.automaticLoadFixture();
  check(Paths.existenceChecks==1 && Paths.textReads==1 && Scene3DRuntime.allocations==1,'enabled automatic loader opens an available stage scene once');
  game=reset();game.curStage='missing';game.automaticLoadFixture();
  check(Paths.existenceChecks==1 && Paths.textReads==0 && Scene3DRuntime.allocations==0 && errors(game)==0,'a missing optional automatic scene leaves ordinary gameplay alone');

  game=reset();Assets.values.remove('assets/shared/'+selected);
  check(game.create3DSceneFromJSON(sceneText()),'a stale selected model does not prevent the authored scene from loading');
  check(game.scene3D.definition.objects[0].path=='models3d/authored.obj' && errors(game)==0,'real catalog fallback preserves the authored path without a renderer error');
  ClientPrefs.data.scene3dModel='../../invalid.obj';
  check(game.create3DSceneFromJSON(sceneText()) && game.scene3D.definition.objects[0].path=='models3d/authored.obj','an invalid saved selection also falls back to the authored model');
  ClientPrefs.data.scene3dModel='';
  check(game.create3DSceneFromJSON(sceneText()) && game.scene3D.definition.objects[0].path=='models3d/authored.obj','Scene default keeps the authored model');
  first=game.scene3D;Scene3DRuntime.failNext=true;errorCount=errors(game);
  check(!game.create3DSceneFromJSON(sceneText()),'renderer allocation failure is caught by the production entry point');
  check(first.disposed==1 && game.scene3D==null && game.last3DError=='fixture renderer allocation failed' && errors(game)==errorCount+1,'allocation failure leaves no disposed renderer reference and reports one error');

  game=reset();var lua=new FunkinLua();SceneLuaBridge.install(lua,game);
  check(lua.values.get('supports3D')==true && lua.invoke('is3DEnabled',[])==true,'Lua distinguishes compiled 3D support and the enabled preference');
  check(lua.invoke('getSelected3DModel',[])==selected,'Lua returns the validated selected model path');
  check(lua.invoke('load3DSceneJSON',[sceneText()])==true,'Lua JSON loading delegates to the production scene entry point');
  check(lua.invoke('get3DModelState',['selected'])=='fixture-model-state','Lua forwards model-state queries to the runtime');
  check(lua.invoke('get3DAnimations',['selected']).join(',')=='fixture-animation','Lua forwards animation-name queries to the runtime');
  check(lua.invoke('load3DModel',['scriptDefault','models3d/script-authored.obj'])==true,'existing two-argument Lua model calls remain accepted');
  check(game.scene3D.added[0].path=='models3d/script-authored.obj','Lua model calls keep the authored path unless they explicitly opt in');
  check(lua.invoke('load3DModel',['scriptSelected','models3d/script-authored.obj',null,true])==true && game.scene3D.added[1].path==selected,'Lua explicit opt-in uses the real selected-model pipeline');
  Assets.values.remove('assets/shared/'+selected);
  check(lua.invoke('getSelected3DModel',[])=='','Lua exposes Scene default when a saved selected model disappears');
  check(lua.invoke('load3DModel',['scriptFallback','models3d/script-authored.obj',null,true])==true && game.scene3D.added[2].path=='models3d/script-authored.obj','Lua opt-in falls back to its authored model when the selection is stale');
  ClientPrefs.data.scene3dEnabled=false;first=game.scene3D;Paths.clearAccesses();
  check(lua.invoke('is3DEnabled',[])==false && lua.values.get('supports3D')==true,'Lua preference query changes without losing compiled capability');
  check(lua.invoke('load3DScene',['integration'])==false && first.disposed==1 && game.scene3D==null && noAccess(),'Lua explicit loading honors the disabled gate and unload behavior');
  check(lua.invoke('load3DModel',['withoutScene','models3d/script-authored.obj'])==false,'Lua model calls safely fail with no active renderer');
  check(lua.invoke('get3DModelState',['missing'])=='missing' && lua.invoke('get3DAnimations',['missing']).length==0,'Lua model/animation queries are safe without an active renderer');
  check(lua.invoke('get3DError',[]).indexOf('disabled')>=0,'Lua can inspect the disabled-load reason');

  for(failure in failures) Sys.println('FAIL: '+failure);
  Sys.println('RESULT: '+checks+' PlayState/Lua 3D integration checks, '+failures.length+' failures; real scene parser/catalog/resolver; renderer and asset store are adapters, no GPU/device test.');
  if(failures.length>0) Sys.exit(1);
 }
}
'''


def extract_loaders(source):
    start = source.find('\tpublic function load3DScene(')
    end = source.find('\n\toverride public function draw()', start)
    if start < 0 or end < 0:
        raise SystemExit('Production 3D loader block was not found; update extraction for an intentional refactor.')
    methods = source[start:end]
    for name in ('load3DScene', 'create3DSceneFromJSON', 'unload3DScene', 'disabled3DScene', 'report3DError'):
        if len(re.findall(r'\bfunction\s+' + name + r'\(', methods)) != 1:
            raise SystemExit('Expected exactly one production method: ' + name)
    automatic = re.findall(r'(?m)^[ \t]*if\s*\([^\n]*\)\s*load3DScene\(curStage\);[ \t]*$', source)
    if len(automatic) != 1:
        raise SystemExit('Expected exactly one production automatic scene-load statement.')
    return methods, automatic[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    paths = [ROOT / 'source' / name for name in ['states/PlayState.hx', *PRODUCTION]]
    before = {path: hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
    methods, automatic = extract_loaders(paths[0].read_text())
    state = PLAY_STATE.replace('__PRODUCTION_METHODS__', methods).replace('__AUTOMATIC_LOAD__', automatic)
    with tempfile.TemporaryDirectory(prefix='serein-scene-graphics-') as folder:
        destination = Path(folder)
        files = {**ADAPTERS, 'states/PlayState.hx': state, 'SceneGraphicsIntegration.hx': HARNESS}
        for name, body in files.items():
            path = destination / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(body)
        for name in PRODUCTION:
            path = destination / name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / 'source' / name, path)
        subprocess.run([args.haxe, '-cp', str(destination), '-D', 'SEREIN_3D', '-D', 'MODS_ALLOWED',
                        '-D', 'LUA_ALLOWED', '--run', 'SceneGraphicsIntegration'],
                       cwd=destination, check=True, timeout=30)
    changed = [str(path.relative_to(ROOT)) for path, digest in before.items()
               if hashlib.sha256(path.read_bytes()).hexdigest() != digest]
    if changed:
        raise SystemExit('Production input changed during this regression: ' + ', '.join(changed))
    print('UNCHANGED: production PlayState, scene parser/catalog/Lua bridge and asset resolver inputs.')


if __name__ == '__main__':
    main()

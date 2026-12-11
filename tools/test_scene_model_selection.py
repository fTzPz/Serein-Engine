#!/usr/bin/env python3
"""Run the production model catalog, scene data, and asset resolver without a GPU.

The OpenFL adapter is a virtual asset registry. The Paths adapter supplies fixture
roots and delegates to the real AssetResolver and unchanged production modFolders
method. Discovery uses real directories, files and (where supported) symlinks.
With restored dependencies it also feeds the shipped OBJ bytes to the real pinned
OBJParser and checks its actual geometry normals. No GPU context is created.
These checks do not assert GPU rendering or import support for arbitrary models.
"""
import argparse
from collections import Counter
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = [
    "backend/serein3d/SceneModelCatalog.hx",
    "backend/serein3d/SceneDefinition.hx",
    "backend/AssetResolver.hx",
    "backend/AssetFile.hx",
]
ADAPTERS = {
    "openfl/utils/AssetType.hx": """package openfl.utils;
enum abstract AssetType(String) from String to String {
 public var BINARY="BINARY";public var TEXT="TEXT";public var IMAGE="IMAGE";
}""",
    "openfl/utils/Assets.hx": """package openfl.utils;
class Assets {
 public static var ids:Array<String>=[];
 public static var files:Map<String,Bool>=new Map();
 public static var contents:Map<String,String>=new Map();
 public static var failList=false;public static var failExists=false;
 public static function register(id:String):Void {ids.push(id);files.set(id,true);}
 public static function list(?type:AssetType):Array<String> {
  if(failList)throw 'Unavailable asset registry';return ids.copy();
 }
 public static function exists(id:String,?type:AssetType):Bool {
  if(failExists)throw 'Unavailable asset';return files.exists(id);
 }
 public static function getText(id:String):String return contents.get(id);
}""",
    "backend/Mods.hx": """package backend;
class Mods {
 public static var currentModDirectory:String="current";
 public static var globals:Array<String>=["global-first","global-second"];
 public static function getGlobalMods():Array<String> return globals;
}""",
    "backend/codename/CodenameCompat.hx": """package backend.codename;
class CodenameCompat {
 public static var active=false;
 public static function assetPath(key:String):String return null;
}""",
    "backend/Paths.hx": """package backend;
import openfl.utils.AssetType;
class Paths {
 public static var currentLevel:String="current";
 public static function mods(key:String=""):String return "mods/"+key;
 public static function getSharedPath(file:String=""):String return "assets/shared/"+file;
 public static function getFolderPath(file:String,folder:String="shared"):String return "assets/"+folder+"/"+file;
 public static function getPath(file:String,?type:AssetType=TEXT,?parentfolder:String,?modsAllowed:Bool=true):String
  return AssetResolver.resolvePath(file,type,parentfolder,modsAllowed);
 /* PRODUCTION_MOD_FOLDERS */
}""",
}


def write_sources(destination: Path) -> None:
    """Reusable CPU-only adapters for the graphics integration suite."""
    paths_source = (ROOT / "source/backend/Paths.hx").read_text()
    marker = "    static public function modFolders(key:String):String {"
    start = paths_source.index(marker)
    end = paths_source.index("\n    }", start) + len("\n    }")
    mod_folders = paths_source[start:end]
    for name in PRODUCTION:
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / "source" / name, target)
    for name, body in ADAPTERS.items():
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(body.replace("/* PRODUCTION_MOD_FOLDERS */", mod_folders))


def copy_builtin_models(destination: Path) -> None:
    model_dir = destination / "assets/shared/models3d"
    model_dir.mkdir(parents=True, exist_ok=True)
    for model in ("pyramid", "cube", "crystal"):
        shutil.copy2(ROOT / f"assets/shared/models3d/serein-{model}.obj", model_dir)


def validate_bundled_models() -> None:
    """Check closed, outward-facing, nondegenerate convex OBJ geometry and shared bounds."""
    for model in ("pyramid", "cube", "crystal"):
        path = ROOT / f"assets/shared/models3d/serein-{model}.obj"
        vertices = []
        faces = []
        for line in path.read_text().splitlines():
            parts = line.split()
            if parts and parts[0] == "v":
                vertices.append(tuple(float(value) for value in parts[1:4]))
            elif parts and parts[0] == "f":
                faces.append(tuple(int(value.split("/")[0]) - 1 for value in parts[1:]))
        assert vertices and faces, f"{path.name}: missing geometry"
        bounds = [(min(v[axis] for v in vertices), max(v[axis] for v in vertices)) for axis in range(3)]
        assert bounds == [(-75.0, 75.0), (0.0, 150.0), (-75.0, 75.0)], f"{path.name}: inconsistent bounds"
        edges = Counter()
        directions = Counter()
        volume = 0.0
        for face in faces:
            assert len(face) >= 3 and len(set(face)) == len(face), f"{path.name}: malformed face"
            assert all(0 <= index < len(vertices) for index in face), f"{path.name}: invalid index"
            for first, second in zip(face, face[1:] + face[:1]):
                edges[tuple(sorted((first, second)))] += 1
                directions[(first, second)] += 1
            for index in range(1, len(face) - 1):
                a, b, c = (vertices[face[i]] for i in (0, index, index + 1))
                u = tuple(b[i] - a[i] for i in range(3))
                v = tuple(c[i] - a[i] for i in range(3))
                cross = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
                assert sum(component * component for component in cross) > 0, f"{path.name}: zero-area face"
                center = [(a[i] + b[i] + c[i]) / 3 for i in range(3)]
                center[1] -= 75  # Interior point shared by all three convex models.
                assert sum(center[i] * cross[i] for i in range(3)) > 0, f"{path.name}: inward-facing face"
                volume += sum(a[i] * cross[i] for i in range(3)) / 6
        assert all(count == 2 for count in edges.values()), f"{path.name}: open or nonmanifold mesh"
        assert all(count == directions[(second, first)] for (first, second), count in directions.items()), f"{path.name}: inconsistent winding"
        assert volume > 0, f"{path.name}: empty or inward-facing volume"
    print("RESULT: 3 bundled OBJ meshes have closed outward-facing geometry and matching scene bounds.", flush=True)


def write_fixture(destination: Path) -> bool:
    copy_builtin_models(destination)
    fixtures = {
        "assets/shared/models3d/overlap.obj": "bundled",
        "assets/current/models3d/level-local.obj": "current level",
        "assets/current/models3d/unregistered.obj": "outside the packaged manifest",
        "assets/other/models3d/hidden.obj": "inactive level",
        "mods/current/Models3D/overlap.obj": "active mod",
        "mods/current/Models3D/nested/ship.obj": "nested model",
        "mods/current/Models3D/nested/Upper.OBJ": "uppercase extension",
        "mods/current/Models3D/case/Face.obj": "uppercase filename",
        "mods/current/Models3D/case/face.obj": "lowercase filename",
        "mods/global-first/models3d/overlap.obj": "first global",
        "mods/global-first/models3d/global-only.awd": "global model",
        "mods/global-second/models3d/overlap.obj": "second global",
        "mods/models3d/overlap.obj": "root mod",
        "mods/models3d/root-only.md5mesh": "root model",
        "mods/disabled/models3d/disabled.obj": "disabled mod",
        "assets/shared/models3d/clip.md5anim": "animation clip",
        "assets/shared/models3d/image.png": "image",
        "assets/shared/models3d/modern.glb": "glb",
        "assets/shared/models3d/modern.gltf": "gltf",
        "assets/shared/models3d/export.fbx": "fbx",
        "outside-models/hidden.obj": "outside directory",
    }
    deep = "mods/current/Models3D/deep/" + "/".join(f"level{i:02}" for i in range(20)) + "/last.obj"
    fixtures[deep] = "valid explicit path beyond the discovery depth limit"
    for name, body in fixtures.items():
        path = destination / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body)
    (destination / "assets/shared/models3d/directory.obj").mkdir()
    try:
        models = destination / "mods/current/Models3D"
        (models / "nested/loop").symlink_to(models, target_is_directory=True)
        (models / "escape").symlink_to(destination / "outside-models", target_is_directory=True)
        (models / "broken").symlink_to(destination / "missing-directory", target_is_directory=True)
        return True
    except (OSError, NotImplementedError):
        return False


HARNESS = r'''import backend.Paths;
import backend.Mods;
import backend.serein3d.SceneModelCatalog;
import backend.serein3d.SceneDefinition;
import openfl.utils.Assets;
import sys.FileSystem;
import sys.io.File;
class SceneModelCatalogRegressions {
 static var checks=0;
 static var failures:Array<String>=[];
 static function check(ok:Bool,message:String):Void {
  checks++;if(!ok){failures.push(message);Sys.println("FAIL: "+message);}
 }
 static function contains(values:Array<String>,value:String):Bool return values.indexOf(value)>=0;
 static function rejects(action:Void->Void,message:String):Void {
  var rejected=false;try action() catch(_:Dynamic) rejected=true;check(rejected,message);
 }
 static function stable(value:Dynamic):String {
  if(Std.isOfType(value,Array))return "["+(cast(value,Array<Dynamic>)).map(stable).join(",")+"]";
  if(Type.typeof(value)==TObject) {
   var keys=Reflect.fields(value);keys.sort(Reflect.compare);
   return "{"+keys.map(key->haxe.Json.stringify(key)+":"+stable(Reflect.field(value,key))).join(",")+"}";
  }
  return haxe.Json.stringify(value);
 }
 static function authoredScene():Dynamic {
  return SceneDefinition.parse(haxe.Json.stringify({
   version:1,materials:[{id:"gold",color:"#FFC868"}],
   objects:[
    {id:"rig",type:"group"},
    {id:"chosen",type:"model",path:"models3d/serein-pyramid.obj",useSelectedModel:true,
     material:"gold",parent:"rig",position:[12,34,56],rotation:[1,2,3],scale:[2,3,4],animation:"idle"},
    {id:"fixed",type:"model",path:"models3d/serein-pyramid.obj",useSelectedModel:false},
    {id:"legacy",type:"model",path:"models3d/serein-pyramid.obj"},
    {id:"primitive",type:"cube"},
    {id:"alsoChosen",type:"model",path:"models3d/serein-pyramid.obj",useSelectedModel:true}
   ],
   tracks:[{target:"chosen",property:"rotationY",keys:[{beat:0,value:0},{beat:16,value:360}]}]
  }));
 }
 static function resolvedContents():String return File.getContent(Paths.getPath("models3d/overlap.obj",BINARY));
 static function main():Void {
  Assets.register("assets/shared/models3d/packed-only.obj");
  Assets.register("assets/shared/models3d/packed-only.obj");
  Assets.register("assets/current/models3d/packed-level.dae");
  Assets.register("assets/current/models3d/level-local.obj");
  Assets.register("assets/other/models3d/hidden.obj");
  Assets.register("named:assets/shared/models3d/namespaced-only.obj");
  for(extension in ["ac","3ds","dxf","md2"])Assets.register("assets/shared/models3d/format."+extension);
  var options=SceneModelCatalog.choices();
  check(options[0]=="","default is the first stable ID");
  for(path in [
   "models3d/serein-pyramid.obj","models3d/serein-cube.obj","models3d/serein-crystal.obj",
   "models3d/packed-only.obj","models3d/packed-level.dae","models3d/global-only.awd",
   "models3d/root-only.md5mesh","models3d/nested/ship.obj","models3d/nested/Upper.OBJ",
   "models3d/level-local.obj","models3d/format.ac","models3d/format.3ds","models3d/format.dxf","models3d/format.md2"
  ])check(contains(options,path),"discover supported model: "+path);
  var unique:Map<String,Bool>=new Map();
  for(path in options)unique.set(path,true);
  check([for(_ in unique.keys())true].length==options.length,"duplicate source paths and manifest entries produce one stable ID");
  check(options.filter(path->path=="models3d/overlap.obj").length==1,"mod/global/root/bundled copies merge by relative path");
  check(options.filter(path->path=="models3d/packed-only.obj").length==1,"duplicate packaged entries merge by relative path");
  check(!FileSystem.exists("assets/shared/models3d/packed-only.obj"),"packaged-only test has no native file");
  check(SceneModelCatalog.selectedPath("models3d/packed-only.obj")=="models3d/packed-only.obj","virtual packaged model can be selected");
  for(path in ["models3d/disabled.obj","models3d/hidden.obj","models3d/namespaced-only.obj","models3d/unregistered.obj",
   "models3d/clip.md5anim","models3d/image.png","models3d/modern.glb","models3d/modern.gltf",
   "models3d/export.fbx","models3d/directory.obj"])
   check(!contains(options,path),"exclude unavailable or non-mesh choice: "+path);
  Assets.ids.reverse();
  check(SceneModelCatalog.choices().join("\n")==options.join("\n"),"catalog ordering is independent of packaged enumeration order");
  check(SceneModelCatalog.label("")=="Scene default","default has a readable label");
  check(SceneModelCatalog.label("models3d/serein-cube.obj")=="Serein Cube","bundled model has a readable label");
  check(SceneModelCatalog.label("models3d/a/ship.obj")!=SceneModelCatalog.label("models3d/b/ship.obj"),"subdirectories keep duplicate filenames distinguishable");
  check(SceneModelCatalog.normalizeSelection("models3d\\serein-cube.obj")=="models3d/serein-cube.obj","saved Windows separators normalize to a relative ID");
  check(SceneModelCatalog.normalizeSelection("models3d/nested/Upper.OBJ")=="models3d/nested/Upper.OBJ","extension matching preserves case-sensitive file identity");
  if(Sys.getEnv("SCENE_MODEL_TEST_CASE_SENSITIVE")=="1") {
   check(contains(options,"models3d/case/Face.obj") && contains(options,"models3d/case/face.obj"),"case-sensitive files retain two distinct stable choices");
   check(File.getContent(Paths.getPath("models3d/case/Face.obj",BINARY))!=File.getContent(Paths.getPath("models3d/case/face.obj",BINARY)),"case-sensitive choices resolve to their exact separate files");
  }
  var invalid:Array<Dynamic>=[null,false,27,{},[],"","Scene default","../models3d/serein-cube.obj",
   "/models3d/serein-cube.obj","C:/models3d/serein-cube.obj","https://host/models3d/serein-cube.obj",
   "models3d/../serein-cube.obj","models3d/./serein-cube.obj","models3d//serein-cube.obj",
   "models3d/serein-cube.obj/","models3d/","other/serein-cube.obj","models3d/missing.obj",
   "models3d/clip.md5anim","models3d/image.png","models3d/modern.glb","models3d/directory.obj",
   "models3d/line\nbreak.obj","models3d/nul\x00.obj"];
  for(value in invalid) {
   check(SceneModelCatalog.normalizeSelection(value)=="","invalid or missing choice returns scene default: "+Std.string(value));
   check(SceneModelCatalog.selectedPath(value)==null,"invalid or missing choice has no selected path: "+Std.string(value));
  }
  var deep="models3d/deep/"+[for(i in 0...20)"level"+(i<10?"0":"")+i].join("/")+"/last.obj";
  check(!contains(options,deep),"catalog traversal has a finite nesting bound");
  check(SceneModelCatalog.normalizeSelection(deep)==deep,"a valid saved path remains usable beyond discovery limits");
  if(Sys.getEnv("SCENE_MODEL_TEST_SYMLINKS")=="1") {
   check(!contains(options,"models3d/escape/hidden.obj"),"directory symlinks cannot expand scanning outside the model root");
   check(options.filter(path->path.indexOf("/loop/")>=0).length==0,"canonical directory tracking avoids symlink loops");
  }
  Assets.failList=true;
  check(contains(SceneModelCatalog.choices(),"models3d/serein-cube.obj"),"native and bundled candidates survive an unavailable manifest listing");
  Assets.failList=false;
  Assets.failExists=true;
  check(SceneModelCatalog.normalizeSelection("models3d/packed-only.obj")=="","unavailable virtual asset registry falls back without throwing");
  Assets.failExists=false;

  check(resolvedContents()=="active mod","active mod wins when every provider has the same ID");
  Mods.currentModDirectory="";
  check(resolvedContents()=="first global","first enabled global mod wins after active mod is removed");
  FileSystem.deleteFile("mods/global-first/models3d/overlap.obj");
  check(resolvedContents()=="second global","next global mod supplies a missing model");
  Mods.globals=[];
  check(resolvedContents()=="root mod","root mods folder precedes packaged assets");
  FileSystem.deleteFile("mods/models3d/overlap.obj");
  Assets.register("assets/current/models3d/overlap.obj");
  check(Paths.getPath("models3d/overlap.obj",BINARY)=="assets/current/models3d/overlap.obj","current level's packaged asset precedes shared assets");
  Assets.files.remove("assets/current/models3d/overlap.obj");
  check(resolvedContents()=="bundled","bundled model supplies the final fallback");
  check(!contains(SceneModelCatalog.choices(),"models3d/global-only.awd"),"disabling a global mod removes its otherwise unavailable choices");

  var selected="models3d/serein-cube.obj";
  rejects(()->SceneDefinition.parse('{"version":1,"objects":[{"id":"wrong","type":"model","path":"models3d/serein-pyramid.obj","useSelectedModel":"true"}]}'),"scene opt-in must be a boolean");
  rejects(()->SceneDefinition.parse('{"version":1,"objects":[{"id":"wrong","type":"cube","useSelectedModel":true}]}'),"only scene model objects can opt into replacement");
  var data=authoredScene();
  data.objects[4].useSelectedModel=true;
  var expected=haxe.Json.parse(haxe.Json.stringify(data));
  expected.objects[1].path=selected;expected.objects[5].path=selected;
  var originalNode=data.objects[1],originalTracks=data.tracks,originalObjects=data.objects;
  check(SceneModelCatalog.applySelection(data,selected)==data,"selection returns the same parsed scene");
  check(stable(data)==stable(expected),"only opted-in model paths change, preserving transforms/material/parents/clips/tracks and primitives");
  check(data.objects==originalObjects && data.objects[1]==originalNode && data.tracks==originalTracks,"selection preserves object and track identities");
  for(choice in ["","models3d/missing.obj","models3d/modern.glb"]) {
   var fallback=authoredScene();var before=stable(fallback);
   SceneModelCatalog.applySelection(fallback,choice);
   check(stable(fallback)==before,"default or unusable choice preserves every authored fallback: "+choice);
  }
  var removed=SceneModelCatalog.normalizeSelection("models3d/packed-only.obj");
  Assets.files.remove("assets/shared/models3d/packed-only.obj");
  var fallback=authoredScene();var before=stable(fallback);
  SceneModelCatalog.applySelection(fallback,removed);
  check(stable(fallback)==before,"a selected model removed before scene creation falls back to authored paths");
  var noOptIn=SceneDefinition.parse('{"version":1,"objects":[{"id":"legacy","type":"model","path":"models3d/serein-pyramid.obj"}]}');
  SceneModelCatalog.applySelection(noOptIn,selected);
  check(noOptIn.objects[0].path=="models3d/serein-pyramid.obj","existing authored scenes remain unchanged without opt-in");
  check(SceneModelCatalog.applySelection(null,selected)==null,"empty scene input does not allocate a replacement");
  // A selected rig may carry its own validated local clips, on disk or in an
  // Android-style packaged registry. These replace no scene transforms.
  var rig="models3d/selected-rig.md5mesh",sidecar="assets/shared/"+rig+".json";
  Assets.register("assets/shared/"+rig);Assets.register(sidecar);
  Assets.contents.set(sidecar,'{"animations":[{"name":"idle","path":"models3d/idle.md5anim"}],"animation":"idle","position":[999,999,999]}');
  var rigScene=authoredScene();SceneModelCatalog.applySelection(rigScene,rig);
  check(rigScene.objects[1].path==rig && rigScene.objects[1].animations[0].path=="models3d/idle.md5anim","packaged sidecar binds the selected model and its own animation");
  check(rigScene.objects[1].animation=="idle" && rigScene.objects[1].useSelectedModel==false,"resolved rig cannot be replaced while retaining incompatible clips");
  check(rigScene.objects[1].position[0]==12 && rigScene.objects[1].parent=="rig","sidecar cannot override scene transforms or hierarchy");
  check(rigScene.objects[1].animations!=rigScene.objects[5].animations,"separate selected objects receive independent animation definitions");
  SceneDefinition.object(rigScene.objects[1]);
  check(rigScene.objects[1].animations[0].loop && !rigScene.objects[1].animations[0].stitchFinalFrame,"sidecar receives production clip defaults");
  for(bad in ['[]','{"animations":[{"name":"idle","path":"../escape.md5anim"}]}','{"animations":[{"name":"idle","path":"models3d/clip.md5anim"}],"animation":"missing"}','{"animations":[{"name":"idle","path":"https://example/clip.md5anim"}]}']) {
   Assets.contents.set(sidecar,bad);rejects(()->SceneModelCatalog.applySelection(authoredScene(),rig),"invalid sidecar rejected before scene creation: "+bad);
  }
  Assets.contents.set(sidecar,'{"animations":[{"name":"idle","path":"models3d/idle.md5anim"}]}');
  Mods.currentModDirectory="current";
  File.saveContent("mods/current/Models3D/overlap.obj.json",'{"animation":"mod-native-clip"}');
  check(SceneModelCatalog.modelMetadata("models3d/overlap.obj").animation=="mod-native-clip","model metadata follows active-mod asset precedence");
  File.saveContent("mods/current/Models3D/overlap.obj.json",'{"animations":[{"name":"idle","path":"models3d/idle.md5anim"}]}');
  rejects(()->SceneModelCatalog.modelMetadata("models3d/overlap.obj"),"skeletal clips cannot be attached to an OBJ through metadata");
  if(failures.length>0)throw failures.length+" model catalog checks failed";
  Sys.println("RESULT: "+checks+" model catalog/selection checks passed; production scene data and resolver, no GPU.");
 }
}'''

REAL_OBJ_HARNESS = r'''import away3d.loaders.parsers.OBJParser;
import away3d.core.base.Geometry;
import away3d.core.base.SubGeometryBase;
import away3d.events.Asset3DEvent;
import away3d.primitives.CubeGeometry;
import openfl.utils.ByteArray;
@:access(away3d.loaders.parsers.ParserBase)
@:access(away3d.loaders.parsers.OBJParser)
@:access(away3d.core.base.SubGeometryBase)
@:access(away3d.core.base.ISubGeometry)
class RealModelNormals {
 static function checkNormals(name:String,geometry:Geometry,centerY:Float,expectedTriangles:Int):Void {
  var outward=0,inward=0;
  for(sub in geometry.subGeometries) {
   // The library derives these normals from the parser's actual triangles.
   var normals=(cast sub:SubGeometryBase).faceNormals;
   var vertices=sub.vertexData,indices=sub.indexData;
   for(face in 0...Std.int(indices.length/3)) {
    var center=[0.0,0.0,0.0];
    for(corner in 0...3)for(axis in 0...3)
     center[axis]+=vertices[sub.vertexOffset+sub.vertexStride*indices[face*3+corner]+axis]/3;
    center[1]-=centerY;
    var dot=0.0;
    for(axis in 0...3)dot+=center[axis]*normals[face*3+axis];
    if(Math.isFinite(dot) && dot>1e-6)outward++;else inward++;
   }
  }
  if(inward!=0 || outward!=expectedTriangles)
   throw name+": expected "+expectedTriangles+" outward faces; got "+outward+" outward / "+inward+" inward or invalid";
  Sys.println("RESULT: "+name+" real Away3D geometry: "+outward+" outward / "+inward+" inward triangles.");
 }
 static function main():Void {
  checkNormals("CubeGeometry baseline",new CubeGeometry(150,150,150),0,12);
  for(model in [{name:"pyramid",triangles:6},{name:"cube",triangles:12},{name:"crystal",triangles:8}]) {
   var parser=new OBJParser(),geometry:Geometry=null,meshCount=0;
   parser.addEventListener(Asset3DEvent.GEOMETRY_COMPLETE,function(event:Asset3DEvent){geometry=cast event.asset;});
   parser.addEventListener(Asset3DEvent.MESH_COMPLETE,function(_:Asset3DEvent){meshCount++;});
   var bytes=sys.io.File.getBytes("assets/shared/models3d/serein-"+model.name+".obj");
   // OpenFL's eval-only ByteArray.fromBytes branch cannot resize its empty buffer.
   // Preallocate and copy the original bytes through the real public byte API.
   var input=new ByteArray(bytes.length);
   for(index in 0...bytes.length)input.writeByte(bytes.get(index));
   input.position=0;parser._data=input;
   if(!OBJParser.supportsData(parser._data))throw model.name+": model bytes cannot be auto-detected";
   // Step the production parser synchronously: its timer and the GPU are outside this CPU check.
   parser._frameLimit=10000;parser._lastFrameTime=openfl.Lib.getTimer();
   if(!parser.proceedParsing() || parser.parsingFailure || geometry==null || meshCount!=1)
    throw model.name+": expected one complete mesh from the production OBJ parser";
   checkNormals(model.name,geometry,75,model.triangles);
  }
 }
}'''


def check_real_obj_parser(haxe: str, destination: Path) -> None:
    dependencies = [ROOT / ".haxelib" / name / "pinned" for name in ("openfl", "lime", "away3d")]
    if not all(path.is_dir() for path in dependencies):
        print("NOT RUN: real OBJ parser normals; restore the pinned OpenFL, Lime and Away3D dependencies.", flush=True)
        return
    destination.mkdir(parents=True)
    (destination / "RealModelNormals.hx").write_text(REAL_OBJ_HARNESS)
    subprocess.run(
        [haxe, "-cp", str(destination), "-lib", "openfl", "-lib", "lime", "-lib", "away3d", "--run", "RealModelNormals"],
        cwd=ROOT, check=True, timeout=45,
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--haxe", default=os.environ.get("HAXE", "haxe"))
    args = parser.parse_args()
    validate_bundled_models()
    with tempfile.TemporaryDirectory(prefix="serein-model-selection-") as folder:
        fixture = Path(folder)
        sources = fixture / "sources"
        write_sources(sources)
        symlinks = write_fixture(fixture)
        (sources / "SceneModelCatalogRegressions.hx").write_text(HARNESS)
        environment = os.environ.copy()
        environment["SCENE_MODEL_TEST_SYMLINKS"] = "1" if symlinks else "0"
        upper = fixture / "mods/current/Models3D/case/Face.obj"
        lower = fixture / "mods/current/Models3D/case/face.obj"
        environment["SCENE_MODEL_TEST_CASE_SENSITIVE"] = "1" if upper.read_text() != lower.read_text() else "0"
        subprocess.run(
            [args.haxe, "-D", "MODS_ALLOWED", "-cp", str(sources), "--run", "SceneModelCatalogRegressions"],
            cwd=fixture, env=environment, check=True, timeout=30,
        )
        check_real_obj_parser(args.haxe, fixture / "real-obj")


if __name__ == "__main__":
    main()

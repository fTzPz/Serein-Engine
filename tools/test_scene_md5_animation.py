#!/usr/bin/env python3
"""Run production model loading against pinned Away3D MD5 parsers/animators.

Small two-joint fixtures test actual geometry, loader events, animation binding,
root axes, independent playheads and malformed input. The parser timer is stepped
synchronously and the file adapter preallocates ByteArray for Haxe eval. No GPU.
"""
import argparse
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = ['SceneDefinition', 'SceneModelParser', 'SceneModelAnimation', 'SceneModelLoader']


def md2_fixture():
    """Three real Quake-II-style vertex frames: one triangle moves vertically."""
    uv = struct.pack('<6h', 0, 0, 64, 0, 0, 64)
    triangle = struct.pack('<6H', 0, 1, 2, 0, 1, 2)
    frames = b''
    for index, height in enumerate((20, 30, 20)):
        name = ('idle%02d' % index).encode().ljust(16, b'\0')
        frames += struct.pack('<6f', 1, 1, 1, 0, 0, 0) + name
        frames += bytes((0, 0, height, 0, 20, 0, height, 0, 0, 20, height, 0))
    end = 68 + len(uv) + len(triangle) + len(frames)
    header = struct.pack('<17i', 844121161, 8, 64, 64, 52, 0, 3, 3, 1, 0, 3,
                         68, 68, 68 + len(uv), 68 + len(uv) + len(triangle), end, end)
    return header + uv + triangle + frames
MESH = '''MD5Version 10
commandline ""
numJoints 2
numMeshes 1
joints {
 "root" -1 ( 3 2 1 ) ( 0 0 0 )
 "arm" 0 ( 3 2 6 ) ( 0 0 0 )
}
mesh {
 shader ""
 numverts 3
 vert 0 ( 0 0 ) 0 1
 vert 1 ( 1 0 ) 1 1
 vert 2 ( 0 1 ) 2 1
 numtris 1
 tri 0 0 1 2
 numweights 3
 weight 0 1 1 ( -1 0 0 )
 weight 1 1 1 ( 1 0 0 )
 weight 2 1 1 ( 0 0 1 )
}
'''
CLIP = '''MD5Version 10
commandline ""
numFrames 3
numJoints 2
frameRate 10
numAnimatedComponents 1
hierarchy {
 "root" -1 0 0
 "arm" 0 4 0
}
bounds {
 ( -20 -20 -20 ) ( 20 20 20 )
 ( -20 -20 -20 ) ( 20 20 20 )
 ( -20 -20 -20 ) ( 20 20 20 )
}
baseframe {
 ( 3 2 1 ) ( 0 0 0 )
 ( 0 0 5 ) ( 0 0 0 )
}
frame 0 { 5 }
frame 1 { 7 }
frame 2 { 5 }
'''
ASSETS = r'''package backend.serein3d;
import openfl.utils.ByteArray;
class SceneAssets {
 public static function bytes(path:String):ByteArray {
  var source=sys.io.File.getBytes(path),out=new ByteArray(source.length);
  for(i in 0...source.length)out.writeByte(source.get(i));out.position=0;return out;
 }
}'''
HARNESS = r'''import backend.serein3d.*;
import away3d.animators.SkeletonAnimator;
import away3d.animators.VertexAnimator;
import away3d.animators.states.VertexClipState;
import away3d.entities.Mesh;
import away3d.materials.ColorMaterial;
import away3d.loaders.parsers.MD5MeshParser;
@:access(backend.serein3d.SceneModelLoader)
@:access(away3d.loaders.misc.AssetLoaderToken)
@:access(away3d.loaders.misc.ResourceDependency)
@:access(away3d.loaders.parsers.ParserBase)
class MD5Regressions {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {checks++;if(!ok)throw message;}
 static function rejects(fn:Void->Void,message:String):Void {var rejected=false;try fn() catch(_:Dynamic)rejected=true;check(rejected,message);}
 static function definition(clip:String='idle.md5anim'):Dynamic {
  return SceneDefinition.object({id:'performer',type:'model',path:'fixture.md5mesh',
   animations:[{name:'idle',path:clip,loop:true}],animation:'idle'});
 }
 static function pump(model:SceneModelLoader):Void {
  // Use real parser/loader/event code; only replace the wall-clock timer tick.
  var rounds=0;
  while(rounds++<10 && model.state=='loading') {
   var index=0;
   while(index<model.tokens.length && model.state=='loading') {
    var parser=model.tokens[index++].token._loader.baseDependency.loader.parser;
    parser._frameLimit=10000;
    if(!parser.parsingComplete && !parser.parsingFailure)parser.onInterval();
   }
  }
 }
 static function identity(animator:SkeletonAnimator):Bool {
  var values=animator.globalMatrices;
  for(i in 0...values.length)if(Math.abs(values[i]-((i%12==0||i%12==5||i%12==10)?1:0))>0.00001)return false;
  return true;
 }
 static function animator(model:SceneModelLoader):SkeletonAnimator return cast (cast(model.container.getChildAt(0),Mesh).animator);
 static function main():Void {
  check(!MD5MeshParser.supportsData(SceneAssets.bytes('fixture.md5mesh')),'baseline parser cannot auto-detect raw MD5 mesh bytes');
  check(Std.isOfType(SceneModelParser.model('fixture.MD5MESH'),MD5MeshParser),'explicit case-insensitive model format picks the real MD5 parser');
  rejects(()->SceneModelParser.model('unsupported.glb'),'unsupported format rejected before creating a model');
  rejects(()->SceneDefinition.object({id:'rig',type:'model',path:'fixture.md5mesh',useSelectedModel:true,animations:[{name:'idle',path:'idle.md5anim'}]}),'rig-specific clips cannot be applied to an arbitrary selected geometry');
  rejects(()->SceneDefinition.object({id:'rig',type:'model',path:'fixture.md5mesh',animations:[{name:'idle',path:'idle.md5anim',loop:'false'}]}),'non-boolean loop rejected before loading');
  rejects(()->SceneDefinition.object({id:'rig',type:'model',path:'fixture.md5mesh',animations:[{name:'idle',path:'idle.md5anim'},{name:'idle',path:'idle.md5anim'}]}),'duplicate clip names rejected');
  rejects(()->SceneDefinition.object({id:'rig',type:'model',path:'fixture.md5mesh',animations:[{name:'idle',path:'../idle.md5anim'}]}),'clip paths use the same relative-path constraints as models');
  var loaded=0,errors:Array<String>=[],owned=0,seenMesh:Mesh=null;
  var sharedMaterial=new ColorMaterial(0xFFC868,0.75);sharedMaterial.ambient=0.3;sharedMaterial.specular=0.9;sharedMaterial.bothSides=true;
  var model=new SceneModelLoader(definition(),sharedMaterial);
  model.onLoaded=()->loaded++;model.onError=message->errors.push(message);model.onAsset=_->owned++;model.onMesh=mesh->seenMesh=mesh;
  model.start(SceneAssets.bytes('fixture.md5mesh'));
  check(model.state=='loading' && loaded==0,'model begins asynchronously');
  pump(model);
  check(model.state=='ready' && loaded==1 && errors.length==0,'mesh and external animation finish through actual loader callbacks');
  check(owned>=6 && seenMesh!=null,'scene receives real geometry, skeleton, animation and mesh ownership');
  check(seenMesh.geometry.subGeometries[0].numTriangles==1,'actual MD5 geometry contains the authored triangle');
  var localMaterial:ColorMaterial=cast seenMesh.material;
  check(localMaterial!=sharedMaterial && localMaterial.color==sharedMaterial.color && localMaterial.alpha==0.75
   && localMaterial.ambient==0.3 && localMaterial.specular==0.9 && localMaterial.bothSides,'animated model gets its own material program with authored color, alpha, lighting and culling');
  var first=animator(model);
  check(first!=null && first.skeleton.numJoints==2 && first.animationSet.hasAnimation('idle'),'skeleton/set/clip are attached to the real mesh animator');
  check(!first.autoUpdate && !first.updatePosition,'song clock owns time and root motion cannot accumulate stage-offset drift');
  first.play('idle',null,0);var start=first.time;first.update(start);
  check(identity(first),'rest pose matches inverse bind matrices for translated root and child joints');
  first.update(start+100);
  check(!identity(first),'second clip frame deforms the skeleton');
  check(Math.abs(first.globalMatrices[12+7]-2)<0.00001,'MD5 Z-up animation maps to the mesh Y-up coordinate system');
  first.update(start);
  check(identity(first),'backward song seek restores the rest pose without accumulating root transforms');
  check(seenMesh.x==0 && seenMesh.y==0 && seenMesh.z==0,'animation does not overwrite authored mesh placement');
  var secondModel=new SceneModelLoader(definition(),sharedMaterial);secondModel.start(SceneAssets.bytes('fixture.md5mesh'));pump(secondModel);
  var second=animator(secondModel);second.play('idle',null,0);second.update(second.time);
  first.update(start+100);
  check(first!=second && first.animationSet!=second.animationSet && identity(second),'instances of one file have independent animation sets and playheads');
  check((cast(secondModel.container.getChildAt(0),Mesh)).material!=localMaterial,'independent animation libraries never share a material GPU program');
  var failedLoaded=0,failedErrors=0;
  var mismatch=new SceneModelLoader(definition('wrong.md5anim'),null);
  mismatch.onLoaded=()->failedLoaded++;mismatch.onError=_->failedErrors++;
  mismatch.start(SceneAssets.bytes('fixture.md5mesh'));pump(mismatch);
  check(mismatch.state=='error' && failedLoaded==0 && failedErrors==1,'same joint count with wrong joint names is rejected before skinning');
  var malformed=new SceneModelLoader(SceneDefinition.object({id:'bad',type:'model',path:'broken.md5mesh'}),null);
  malformed.onError=_->failedErrors++;malformed.start(SceneAssets.bytes('broken.md5mesh'));pump(malformed);
  check(malformed.state=='error' && failedErrors==2,'parser timer exception is converted into one handled model error');
  var stopped=new SceneModelLoader(definition(),null);stopped.onLoaded=()->loaded++;stopped.start(SceneAssets.bytes('fixture.md5mesh'));stopped.dispose();
  check(stopped.state=='disposed' && stopped.tokens.length==0,'disposing a pending load removes parser listeners');
  stopped.dispose();
  var md2=new SceneModelLoader(SceneDefinition.object({id:'vertex',type:'model',path:'fixture.md2',animation:'idle'}),null);
  md2.onError=message->Sys.println(message);
  md2.start(SceneAssets.bytes('fixture.md2'));pump(md2);
  check(md2.state=='ready','actual MD2 geometry and clips finish loading');
  var vertexMesh:Mesh=cast md2.container.getChildAt(0);
  check(Std.isOfType(vertexMesh.animator,VertexAnimator),'MD2 parser animation set is connected to a real VertexAnimator');
  var vertex:VertexAnimator=cast vertexMesh.animator;
  check(vertex.animationSet.hasAnimation('idle') && !vertex.autoUpdate && !vertex.updatePosition,'MD2 authored clip is available on a song-owned clock');
  vertex.play('idle',null,0);var vstart=vertex.time;vertex.update(vstart);
  var vstate:VertexClipState=cast vertex.activeState;
  var original=vstate.currentGeometry.subGeometries[0];
  var height=original.vertexData[original.vertexOffset+1];
  vertex.update(vstart+166);
  var moved=vstate.currentGeometry.subGeometries[0];
  check(moved!=original && moved.vertexData[moved.vertexOffset+1]-height==10,'MD2 time advances to the real deformed vertex frame');
  vertex.update(vstart);
  check(vstate.currentGeometry.subGeometries[0]==original,'MD2 backward seek restores the original vertex geometry');
  var bloom=new SceneModelLoader(SceneDefinition.object({id:'bloom',type:'model',path:'models3d/serein-bloom.md5mesh',animations:[{name:'bloom',path:'models3d/serein-bloom-idle.md5anim'}]}),null);
  bloom.start(SceneAssets.bytes('models3d/serein-bloom.md5mesh'));pump(bloom);
  check(bloom.state=='ready','bundled Bloom sample loads through the real production model and clip parsers');
  var bloomMesh:Mesh=cast bloom.container.getChildAt(0),bloomAnimator=animator(bloom);
  check(bloomMesh.geometry.subGeometries[0].numTriangles==40 && bloomAnimator.skeleton.numJoints==5,'bundled Bloom has forty triangles and its five authored joints');
  bloomAnimator.play('bloom',null,0);var bstart=bloomAnimator.time;bloomAnimator.update(bstart);
  check(identity(bloomAnimator),'bundled Bloom first pose matches its actual inverse bind matrices');
  bloomAnimator.update(bstart+500);
  check(!identity(bloomAnimator),'bundled Bloom clip really deforms the mesh rig');
  for(value in bloomAnimator.globalMatrices)check(Math.isFinite(value),'bundled Bloom animated matrices remain finite');
  bloomAnimator.update(bstart);check(identity(bloomAnimator),'bundled Bloom can seek backward without drift');
  for(value in [model,secondModel,mismatch,malformed,md2,bloom])value.dispose();
  check(loaded==1,'disposed asynchronous work cannot emit a late loaded callback');
  Sys.println('RESULT: '+checks+' production MD5/MD2 loader/animation checks passed; pinned Away3D geometry, skeleton, events, vertex frames and matrices; no GPU.');
 }
}'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='serein-md5-') as directory:
        dest = Path(directory)
        package = dest / 'backend/serein3d'
        package.mkdir(parents=True)
        for name in PRODUCTION:
            shutil.copy2(ROOT / 'source/backend/serein3d' / (name + '.hx'), package)
        (package / 'SceneAssets.hx').write_text(ASSETS)
        (dest / 'MD5Regressions.hx').write_text(HARNESS)
        (dest / 'fixture.md5mesh').write_text(MESH)
        (dest / 'broken.md5mesh').write_text('MD5Version 11\n')
        (dest / 'idle.md5anim').write_text(CLIP)
        (dest / 'wrong.md5anim').write_text(CLIP.replace('"arm" 0 4 0', '"different" 0 4 0'))
        (dest / 'fixture.md2').write_bytes(md2_fixture())
        (dest / 'models3d').mkdir()
        for name in ['serein-bloom.md5mesh', 'serein-bloom-idle.md5anim']:
            shutil.copy2(ROOT / 'assets/shared/models3d' / name, dest / 'models3d' / name)
        command = [args.haxe, '-cp', str(dest), '-D', 'SEREIN_3D', '-lib', 'openfl', '-lib', 'lime', '-lib', 'away3d', '--run', 'MD5Regressions']
        subprocess.run(command, cwd=dest, check=True, timeout=60)


if __name__ == '__main__':
    main()

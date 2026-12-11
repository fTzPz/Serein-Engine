#!/usr/bin/env python3
"""Check camera pixel rectangles using the real pinned Flixel/OpenFL classes.

The production filter's actual init/clone methods and real ShaderBuffer
snapshots are exercised without a GPU context. Pixel rendering is covered
separately by test_codename_camera_helpers_gles.py. Arbitrary atlas frame
inference is not claimed: authored atlas rectangles and whole-image sprites
are covered here.
"""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = (
    'backend/RuntimeShaderCamera.hx', 'backend/RuntimeShaderFilter.hx',
    'shaders/ErrorHandledShader.hx', 'backend/codename/CodenameShaderSource.hx',
    'mobile/backend/MobileShader.hx', 'mobile/backend/GlslCompat.hx',
)
HARNESS = r'''import backend.RuntimeShaderCamera as Camera;
import backend.RuntimeShaderFilter;
import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxCamera;
import flixel.addons.display.FlxRuntimeShader;
import openfl.display.BitmapData;
import openfl.display.ShaderParameter;
import openfl.display._internal.ShaderBuffer;
import openfl.filters.ShaderFilter;
import shaders.ErrorHandledShader.ErrorHandledRuntimeShader;
@:access(flixel.FlxG)
@:access(flixel.system.frontEnds.CameraFrontEnd)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.BitmapData)
@:access(openfl.filters.BitmapFilter)
class RuntimeCameraTests {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {checks++;if(!ok)throw message;}
 static function same(actual:Array<Float>,expected:Array<Float>,message:String):Void {
  check(actual!=null && actual.length==expected.length,message+' (length)');
  for(i in 0...expected.length)check(Math.abs(actual[i]-expected[i])<0.0001,message+' ['+i+']');
 }
 static function parameter(shader:FlxRuntimeShader):ShaderParameter<Float> return cast Reflect.field(shader.data,'_camSize');
 static function makeShader():ErrorHandledRuntimeShader return new ErrorHandledRuntimeShader('camera-fixture','#pragma header\nuniform vec4 _camSize;\nvoid main(){gl_FragColor=flixel_texture2D(bitmap,openfl_TextureCoordv);}');
 static function main():Void {
  FlxG.game=Type.createEmptyInstance(FlxGame);@:bypassAccessor FlxG.updateFramerate=60;
  FlxG.width=1280;FlxG.height=720;FlxG.renderBlit=false;FlxG.renderTile=true;
  FlxG.scaleMode.scale.set(1.5,0.75);
  var a=new FlxCamera(12,30,640,360,2);
  var b=new FlxCamera(20,40,320,200,1);
  FlxG.cameras.list=[a,b];
  same(Camera.cameraRect(a,1),[0,0,1920,540],'viewport uses initial zoom and both scale axes');
  same(Camera.cameraRect(a,2),[0,0,3840,1080],'high DPI scales viewport pixels');
  a.zoom=0.5;
  same(Camera.cameraRect(a,1),[0,0,1920,540],'live scene zoom does not resize viewport');
  same(Camera.cameraRect(a,Math.NaN),[0,0,1920,540],'invalid DPI cannot create non-finite uniforms');
  check(Camera.cameraRect(null)==null,'missing camera leaves binding absent');
  var shader=makeShader();
  var first=new RuntimeShaderFilter(shader,a);
  first.leftExtension=3;first.rightExtension=4;first.topExtension=5;first.bottomExtension=6;
  first.blendMode=openfl.display.BlendMode.ADD;
  var clone:RuntimeShaderFilter=cast first.clone();
  check(clone!=first && clone.camera==a && clone.shader==shader,'clone keeps live target and shader identity');
  check(clone.leftExtension==3 && clone.rightExtension==4 && clone.topExtension==5 && clone.bottomExtension==6 && clone.blendMode==openfl.display.BlendMode.ADD,'clone preserves parent filter settings');
  check(clone.__initShader(null,0,null)==shader,'actual filter init returns its shader with no preserved bitmap');
  same(parameter(shader).value,[0,0,1920,540],'actual pass receives viewport rectangle');
  a.width=800;
  clone.__initShader(null,0,null);
  same(parameter(shader).value,[0,0,2400,540],'clone follows later viewport resize');
  var second=new RuntimeShaderFilter(shader,b);
  second.__initShader(null,0,null);
  same(parameter(shader).value,[0,0,480,150],'same shader binds second camera at its own pass');
  clone.__initShader(null,0,null);
  same(parameter(shader).value,[0,0,2400,540],'first camera can render again after shared shader reuse');
  a.flashSprite.filters=[first];
  check(Std.isOfType(a.flashSprite.__filters[0],RuntimeShaderFilter),'real DisplayObject filter cloning preserves custom filter class');
  var displayClone:RuntimeShaderFilter=cast a.flashSprite.__filters[0];
  a.height=400;displayClone.__initShader(null,0,null);
  same(parameter(shader).value,[0,0,2400,600],'real DisplayObject clone retains live camera');

  // OpenFL may retain larger cache textures or grow a cache by 25 percent.
  // These allocations are intentionally unrelated to viewport dimensions.
  var cacheA=new BitmapData(3000,2000,true,0);
  var cacheB=new BitmapData(1024,512,true,0);
  var cacheB2=new BitmapData(1024,512,true,0);
  a.flashSprite.__cacheBitmapData=cacheA;
  b.flashSprite.__cacheBitmapData=cacheB;b.flashSprite.__cacheBitmapData2=cacheB2;
  a.filters=[new ShaderFilter(shader)];b.filters=[new ShaderFilter(shader)];
  shader.bitmap.input=cacheB2;parameter(shader).value=null;Camera.update(shader);
  same(parameter(shader).value,[0,0,480,150],'plain filter recognizes the second ping-pong cache instead of list order');
  shader.bitmap.input=cacheA;Camera.update(shader);
  same(parameter(shader).value,[0,0,2400,600],'oversized retained allocation does not change camera coordinates');
  a.width=600;Camera.update(shader);
  same(parameter(shader).value,[0,0,1800,600],'plain filter updates after camera resize');
  var whole=new BitmapData(80,40,true,0);
  whole.__textureWidth=128;whole.__textureHeight=64;
  shader.bitmap.input=whole;parameter(shader).value=[10,20,30,40];Camera.update(shader);
  same(parameter(shader).value,[10,20,30,40],'unrelated sprite input preserves explicit rectangle despite camera attachment');
  parameter(shader).value=null;Camera.update(shader);
  same(parameter(shader).value,[0,0,80,40],'whole-image bounds exclude physical texture padding');
  shader.bitmap.input=null;parameter(shader).value=null;Camera.update(shader);
  check(parameter(shader).value==null,'ambiguous unbound shared shader does not select an arbitrary camera');
  b.filters=[];Camera.update(shader);
  same(parameter(shader).value,[0,0,1800,600],'single camera can bind before its first input exists');

  FlxG.cameras.list=[];
  shader.bitmap.input=whole;parameter(shader).value=null;
  var buffer=new ShaderBuffer();buffer.update(shader);
  Camera.updateBuffer(shader,buffer);
  check(buffer.overrideFloatCount==1 && buffer.overrideFloatNames[0]=='_camSize','buffer receives an actual uniform override');
  same(buffer.overrideFloatValues[0],[0,0,80,40],'buffer uses captured whole-image logical bounds');
  check(parameter(shader).value==null,'buffer fallback does not mutate live shader or author a stale rectangle');
  Camera.updateBuffer(shader,buffer);
  check(buffer.overrideFloatCount==1,'repeated buffered draws do not accumulate overrides');
  parameter(shader).value=[12,9,32,16];buffer.update(shader);
  parameter(shader).value=[0,0,999,999];Camera.updateBuffer(shader,buffer);
  check(buffer.overrideFloatCount==0,'authored atlas rectangle in immutable snapshot is preserved');
  parameter(shader).value=null;buffer.update(shader);
  buffer.addFloatOverride('_camSize',[4,5,24,12]);Camera.updateBuffer(shader,buffer);
  same(buffer.overrideFloatValues[0],[4,5,24,12],'earlier explicit draw override is preserved');
  buffer.overrideFloatValues[0]=[0,0,0,0];Camera.updateBuffer(shader,buffer);
  check(buffer.overrideFloatCount==1,'invalid existing override is replaced in place');
  same(buffer.overrideFloatValues[0],[0,0,80,40],'invalid draw override becomes a finite whole-image rectangle');
  var plain=new FlxRuntimeShader('#pragma header\nvoid main(){gl_FragColor=flixel_texture2D(bitmap,openfl_TextureCoordv);}');
  Camera.update(plain);Camera.updateBuffer(plain,new ShaderBuffer());
  check(Reflect.field(plain.data,'_camSize')==null,'unrelated shaders do not gain a camera parameter');

  // One runtime instance can move from camera filtering to a whole-image
  // sprite. Automatic camera state is scoped to uniform upload, never authored.
  Camera.restore(shader);parameter(shader).value=null;
  FlxG.cameras.list=[a,b];a.filters=[first];b.filters=[];
  FlxG.scaleMode.scale.x=1.13;
  shader.bitmap.input=cacheA;first.__initShader(null,0,null);
  check(shader.cameraUniformState.active,'filter pass marks its automatic rectangle');
  shader.bitmap.input=whole;buffer.update(shader);Camera.updateBuffer(shader,buffer);
  same(buffer.overrideFloatValues[0],[0,0,80,40],'active camera snapshot cannot masquerade as authored sprite bounds, including Float32 rounding');
  Camera.restore(shader);
  check(parameter(shader).value==null && !shader.cameraUniformState.active,'successful upload restore leaves the original unbound value');
  buffer.update(shader);Camera.updateBuffer(shader,buffer);
  same(buffer.overrideFloatValues[0],[0,0,80,40],'camera then whole-image sprite uses image bounds after upload');
  FlxG.scaleMode.scale.x=1.5;
  shader.bitmap.input=cacheA;Camera.update(shader);
  same(parameter(shader).value,[0,0,1800,600],'same shader can return from sprite use to camera use');
  Camera.restore(shader);
  parameter(shader).value=[9,10,22,11];var authored=parameter(shader).value;
  first.__initShader(null,0,null);shader.bitmap.input=whole;
  buffer.update(shader);Camera.updateBuffer(shader,buffer);
  same(buffer.overrideFloatValues[0],[9,10,22,11],'active automatic snapshot restores an existing authored sprite rectangle');
  Camera.restore(shader);
  check(parameter(shader).value==authored,'camera upload restores the exact authored array');
  first.__initShader(null,0,null);parameter(shader).value=[2,3,15,16];Camera.restore(shader);
  same(parameter(shader).value,[2,3,15,16],'explicit replacement during binding is not overwritten by restore');
  first.__initShader(null,0,null);parameter(shader).value[2]=17;Camera.restore(shader);
  check(parameter(shader).value[2]==17,'an in-place author edit is not discarded');
  parameter(shader).value=null;shader.bitmap.input=cacheA;
  var uploadFailed=false;
  try @:privateAccess shader.__updateGL() catch(error:Dynamic) uploadFailed=true;
  check(uploadFailed,'headless fixture reaches the real upload hook and fails without a GL context');
  check(parameter(shader).value==null && !shader.cameraUniformState.active,'real runtime upload failure also restores authored state');
  Sys.println('RESULT: '+checks+' real Flixel/OpenFL camera/filter/buffer checks passed; no GPU in this suite.');
 }
}'''


def main():
    with tempfile.TemporaryDirectory(prefix='serein-camera-binding-') as temporary:
        dest = Path(temporary)
        for relative in PRODUCTION:
            path = dest/relative
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT/'source'/relative, path)
        (dest/'RuntimeCameraTests.hx').write_text(HARNESS)
        (dest/'backend/ClientPrefs.hx').write_text("package backend;class ClientPrefs {public static var data={shaders:true,mobileShaderPrecision:'High'};}")
        (dest/'import.hx').write_text('import backend.ClientPrefs;import sys.FileSystem;import sys.io.File;import flixel.system.FlxAssets.FlxShader;using StringTools;')
        subprocess.run(['haxe', '-lib', 'flixel', '-lib', 'flixel-addons', '-lib', 'openfl', '-lib', 'lime',
                        '-cp', str(dest), '-D', 'lime_cffi', '-D', 'lime-native', '-D', 'FLX_MOUSE',
                        '-main', 'RuntimeCameraTests', '-neko', str(dest/'tests.n')], cwd=ROOT, check=True, timeout=90)
        env = os.environ.copy()
        lime = subprocess.check_output(['haxelib', 'path', 'lime'], cwd=ROOT, text=True).splitlines()[0]
        native = Path(lime).parent/'ndll'/('Windows64' if os.name == 'nt' else 'Linux64')
        env['NEKOPATH'] = str(native)+os.pathsep+env.get('NEKOPATH', '')
        subprocess.run(['neko', str(dest/'tests.n')], cwd=ROOT, env=env, check=True, timeout=60)


if __name__ == '__main__':
    main()

#!/usr/bin/env python3
"""Execute real Neko CFFI/NDLL calls and shader bindings with a display double.

This checks native function reflection and shader file/uniform bindings, not a GPU
or the Windows ABI. It uses Neko's shipped std.ndll as the known native library.
"""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
FILES={
'import.hx':'import sys.io.File;import sys.FileSystem;import backend.ClientPrefs;using StringTools;',
'backend/ClientPrefs.hx':'package backend;class ClientPrefs {public static var data={shaders:true};}',
'openfl/display/BitmapData.hx':'package openfl.display;class BitmapData {public function new() {} }',
'openfl/display/Shader.hx':'package openfl.display;class Shader {}',
'openfl/display/ShaderParameter.hx':'package openfl.display;class ShaderParameter<T> {}',
'openfl/display/ShaderInput.hx':'package openfl.display;class ShaderInput<T> {}',
'openfl/display/ShaderParameterType.hx':'package openfl.display;class ShaderParameterType {}',
'shaders/ErrorHandledShader.hx':'''package shaders;
class ErrorHandledRuntimeShader {
 public var shaderName:String;public var glFragmentSource:String;public var glVertexSource:String;
 public var __data:Dynamic;
 public var __glSourceDirty:Bool=true;
 public var data(get,never):Dynamic;
 function get_data():Dynamic {if(__data==null) __data={amount:{value:[0.0]},color:{value:[0.0,0.0,0.0]},flip:{value:[false]},image:{input:null}};return __data;}
 function __init():Void {get_data();}
 public function new(name:String,?fragment:String,?vertex:String) {shaderName=name;glFragmentSource=fragment;glVertexSource=vertex;}
 public function refreshFailureState():Void {}
 function __createGLProgram(vertex:String,fragment:String):lime.graphics.opengl.GLProgram return null;
}
''',
'NativeApiTests.hx':'''import backend.codename.CodenameModAssets as A;
import backend.codename.CodenameNdll;
import backend.codename.CodenameShader;
import backend.codename.CodenameShader.CodenameCustomShader;
using StringTools;
@:access(backend.codename.CodenameNdll)
class NativeApiTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  var root=Sys.args()[0];A.mount(root);
  var shader=CodenameShader.fromFile(A.find("shaders/demo.frag"));
  check(shader.glFragmentSource=="#version 120\nfragment-source","fragment loaded through mod tree with Codename GLSL version");
  check(shader.glVertexSource=="#version 120\nvertex-source","absolute fragment path finds paired vertex");
  var interp=new hscript.Interp();interp.variables.set("shader",shader);interp.variables.set("CustomShader",CodenameCustomShader);
  interp.variables.set("NdllUtil",CodenameNdll);var parser=new hscript.Parser();parser.allowTypes=true;
  interp.execute(parser.parseString('shader.amount=0.75;shader.color=[1.0,0.5,0.0];shader.flip=true;var native=NdllUtil.getFunction("kernel","math_pow",2);var result=native(2.0,4.0);var loaded=new CustomShader("demo");'));
  check(shader.hget("amount")==0.75,"HScript scalar uniform setter and getter");
  var color:Array<Dynamic>=shader.hget("color");check(color.length==3 && color[1]==0.5,"vector uniform binding");
  check(shader.hget("flip")==true,"boolean uniform binding");
  var bitmap=new openfl.display.BitmapData();shader.hset("image",bitmap);check(shader.hget("image")==bitmap,"texture input binding");
  check(interp.variables.get("result")==16,"real CFFI primitive callable through HScript");
  check((cast interp.variables.get("loaded"):CodenameCustomShader).glVertexSource=="#version 120\nvertex-source","CustomShader file constructor");
  var fn=CodenameNdll.getFunction("kernel","math_sqrt",1);check(Reflect.callMethod(null,fn,[81.0])==9,"native function wrapped for Reflect calls");
  var failed=false;try Reflect.callMethod(null,fn,[]) catch(e:Dynamic) failed=true;check(failed,"wrong native arity reported");
  failed=false;try CodenameNdll.getFunctionFromPath("/not-a-mod/lib.ndll","missing",0) catch(e:Dynamic) failed=true;check(failed,"native library cannot escape mod tree");
  var missing=CodenameNdll.getFunction("missing","missing",0);
  check(Reflect.isFunction(missing),"unused optional native function loads lazily");
  failed=false;try Reflect.callMethod(null,missing,[]) catch(e:Dynamic) failed=true;check(failed,"missing platform library reported on invocation");
  failed=false;try shader.hset("nonexistent",1) catch(e:Dynamic) failed=true;check(failed,"unknown shader uniform reported");
  backend.ClientPrefs.data.shaders=false;
  var disabled=new CodenameCustomShader("missing-while-disabled");
  check(disabled.glFragmentSource==null && disabled.glVertexSource==null,"disabled effects do not read mod shader files");
  disabled.hset("nonexistent",1);
  check(disabled.hget("amount")==0.0,"disabled shader ignores uniform updates");
  backend.ClientPrefs.data.shaders=true;
  for(arity in 0...26) {
   var args:Array<Dynamic>=[for(i in 0...arity) i];
   var closure=Reflect.makeVarArgs(function(values:Array<Dynamic>) return values.length);
   check(CodenameNdll.invoke(closure,args)==arity,"direct native wrapper arity "+arity);
  }
  Sys.println("PASS: "+count+" Codename shader bindings and actual Neko NDLL checks");
 }
}
''',
'mod/shaders/demo.frag':'fragment-source',
'mod/shaders/demo.vert':'vertex-source',
}

if __name__=='__main__':
 with tempfile.TemporaryDirectory(prefix='psych-codename-native-api-') as temporary:
  dest=Path(temporary)
  for name,text in FILES.items():
   path=dest/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text)
  for name in ['CodenameModAssets','CodenameModLayout','CodenameData','CodenameNdll','CodenameShader','CodenameShaderSource']:
   path=dest/'backend/codename'/f'{name}.hx';path.parent.mkdir(parents=True,exist_ok=True)
   shutil.copy2(ROOT/'source/backend/codename'/f'{name}.hx',path)
  path=dest/'mobile/backend/MobileShader.hx';path.parent.mkdir(parents=True,exist_ok=True)
  shutil.copy2(ROOT/'source/mobile/backend/MobileShader.hx',path)
  neko=Path(shutil.which('neko')).resolve()
  std_candidates=[neko.parent/'std.ndll',neko.parent.parent/'lib/neko/std.ndll',
                  neko.parent.parent/'lib/x86_64-linux-gnu/neko/std.ndll']
  std=next((p for p in std_candidates if p.exists()),None)
  if std is None:
   raise SystemExit('Neko std.ndll is required for native API checks')
  native=dest/'mod/ndlls/kernel-linux.ndll';native.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(std,native)
  subprocess.run(['haxe','-lib','lime','-cp',str(ROOT/'vendor/hscript-improved'),'-cp',str(dest),'-D','HSCRIPT_ALLOWED',
   '-D','linux','-D','lime_cffi','-D','hscriptPos','-main','NativeApiTests','-neko',str(dest/'tests.n')],cwd=ROOT,check=True)
  subprocess.run(['neko',str(dest/'tests.n'),str(dest/'mod')],cwd=dest,check=True)

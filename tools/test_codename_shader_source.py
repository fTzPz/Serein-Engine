#!/usr/bin/env python3
"""Check the real shader version/default adapter against unchanged Shucks shaders."""
from pathlib import Path
import shutil, subprocess, sys, tempfile
ROOT=Path(__file__).resolve().parents[1]
CODE=r'''
import backend.codename.CodenameShaderSource;
class ShaderSourceTests {
 static var count=0;
 static function check(ok:Bool,message:String):Void {if(!ok) throw message;count++;}
 static function main():Void {
  var literal="uniform float amount=1.0;\nuniform int mode=19;\nuniform vec3 color=vec3(0.5);\nuniform bool enabled=true;";
  var desktop=CodenameShaderSource.prepare(literal);
  check(StringTools.startsWith(desktop,"#version 120\n"),"desktop shader defaults to Codename-compatible GLSL 120");
  check(CodenameShaderSource.prepare("#version 150\nvoid main(){}","120").indexOf("#version 150")==0,"explicit shader version is retained");
  var assembled=CodenameShaderSource.program("#ifdef GL_ES\nprecision highp float;\n#endif\n"+desktop);
  check(StringTools.startsWith(assembled,"#version 120\n#ifdef GL_ES") && assembled.lastIndexOf("#version")==0,"version precedes OpenFL's generated precision header");
  var mobile=CodenameShaderSource.prepare("#version 120\n"+literal,null,true);
  check(mobile.indexOf("#version")==-1 && mobile.indexOf("=1.0")==-1 && mobile.indexOf("=19")==-1,"GLES source removes desktop version and uniform initializers");
  var defaults=CodenameShaderSource.defaults(literal);
  check(defaults["amount"][0]==1.0 && defaults["mode"][0]==19,"float and integer defaults are retained separately");
  check(defaults["color"].length==3 && defaults["color"][2]==0.5 && defaults["enabled"][0]==true,"vector and boolean defaults are retained");
  var macroSource="#define UNIFORM uniform\nuniform float uScale;\nuniform highp vec4 uCameraBounds;\nUNIFORM Light lights[8];";
  var reflection=CodenameShaderSource.reflectionSource(macroSource);
  check(reflection.indexOf("uniform uniform")==-1 && reflection.indexOf("#define")==-1,"preprocessor text cannot produce a reflected float field");
  check(reflection.indexOf("uniform float uScale")>=0 && reflection.indexOf("uniform vec4 uCameraBounds")>=0,"real typed uniforms remain discoverable");
  check(macroSource.indexOf("#define UNIFORM uniform")>=0,"GPU source keeps the struct-uniform macro");
  var continuation="#define DECL uniform \\\n float fake;\nuniform vec2 actual;";
  var reflectedContinuation=CodenameShaderSource.reflectionSource(continuation);
  check(reflectedContinuation.indexOf("fake")==-1 && reflectedContinuation.indexOf("uniform vec2 actual")>=0,"continued macro bodies stay out of shader reflection");
  for(path in Sys.args()) {
   var raw=sys.io.File.getContent(path),values=CodenameShaderSource.defaults(raw);
   check(CodenameShaderSource.prepare(raw).indexOf("#version 120\n")==0,"unchanged Shucks shader receives GLSL version: "+path);
   check(!~/uniform\s+\w+\s+\w+\s*=/.match(CodenameShaderSource.prepare(raw,null,true)),"unchanged Shucks shader has valid GLES uniform declarations: "+path);
   if(path.indexOf("purple")!=-1) check(values["r"][0]==0 && values["g"][0]==0 && values["b"][0]==0,"Hotfix purple keeps its default channels");
   if(path.indexOf("water")!=-1) check(values["intensityMod"][0]==1 && values["intensityModX"][0]==1 && values["intensityModY"][0]==1,"Collection water keeps its default multipliers");
  }
  Sys.println("PASS: "+count+" real shader source/default checks");
 }
}
'''
with tempfile.TemporaryDirectory(prefix='codename-shader-source-') as d:
 dest=Path(d);package=dest/'backend/codename';package.mkdir(parents=True)
 shutil.copy2(ROOT/'source/backend/codename/CodenameShaderSource.hx',package)
 (dest/'ShaderSourceTests.hx').write_text(CODE)
 subprocess.run(['haxe','-cp',str(dest),'--run','ShaderSourceTests',*sys.argv[1:]],cwd=ROOT,check=True)

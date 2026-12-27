#!/usr/bin/env python3
"""Compile GLES compatibility cases with production adapters and glslang."""
from pathlib import Path
import argparse,os,shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
HEADER='uniform vec2 size; varying vec2 coord;\n'
CASES={
 'globals':HEADER+'vec2 uv=coord; vec2 pixel=uv*size; void main(){gl_FragColor=vec4(pixel,0.0,1.0);}',
 'alias':HEADER+'#define mainImage main\nvec2 uv=coord; void mainImage(void){gl_FragColor=vec4(uv,0.0,1.0);}',
 'scalar':HEADER+'uniform float amount; void main(){float value=0;value=1;value=(1-value)*amount;if((amount-value)!=0) value=1;gl_FragColor=vec4(value);}',
 'quality':HEADER+'uniform int quality;void main(){float v=1.0/quality;gl_FragColor=vec4(v);}',
 'loop':HEADER+'#define LIMIT 7.\nvoid main(){float v=0.0;for(int i=0;i<LIMIT;i++){v+=float(i);}gl_FragColor=vec4(v);}',
 'suffix':HEADER+'void main(){float v=0.5f;gl_FragColor=vec4(v);}',
 'constant':HEADER+'const float fixedSize=2.0;void main(){gl_FragColor=vec4(fixedSize);}',
 'index':HEADER+'void main(){vec2 values[2];values[0]=vec2(0.0);values[1]=vec2(1.0);int k=1;gl_FragColor=vec4(values[k],0.0,1.0);}',
 'comments':HEADER+'/* vec2 fake=coord; */\nvoid main(){// float ignored=0;\ngl_FragColor=vec4(coord,0.0,1.0);}',
 'integer-vector':HEADER+'uniform ivec2 dims; void main(){vec2 uv=coord/dims;float r=mod(coord.x,dims.x);gl_FragColor=vec4(uv,r,1.0);}',
 'integer-swizzle':HEADER+'uniform ivec2 dims; void main(){vec2 uv=coord/dims.xy;float r=coord.x/dims.y;int index=dims.x-1;gl_FragColor=vec4(uv,r+float(index),1.0);}',
 'desktop-interface':'#version 130\nin vec2 uv;\nout vec4 resultColor;\nuniform sampler2D bitmap;\nvoid main(){resultColor=texture(bitmap,uv);}',
 'desktop-core':'#version 330 core\nin vec2 uv;\nlayout(location=0) out vec4 resultColor;\nuniform sampler2D bitmap;\nvoid main(){resultColor=texture(bitmap,uv);}',
 'derivatives-explicit':'#version 100\n#extension GL_OES_standard_derivatives : enable\nvarying vec2 uv;\nvoid main(){gl_FragColor=vec4(fwidth(uv),0.0,1.0);}',
 'desktop-parameters':'void f(in vec2 uv, out vec4 result){result=vec4(uv,0.0,1.0);}\nvoid main(){f(vec2(0.0),gl_FragColor);}',
 'comment-precision':'// precision highp float;\nvoid main(){gl_FragColor=vec4(1.0);}',
 'derivatives':'#version 100\nvarying vec2 uv;\nvoid main(){gl_FragColor=vec4(fwidth(uv),0.0,1.0);}',
 'texture-2d':HEADER+'uniform sampler2D bitmap; void main(){gl_FragColor=texture(bitmap,coord);}',
 'texture-cube':HEADER+'uniform samplerCube sky; void main(){gl_FragColor=texture(sky,vec3(coord,1.0));}',
 'texture-authored':HEADER+'vec4 texture(float x,vec2 y){return vec4(x,y,1.0);} void main(){gl_FragColor=texture(1.0,coord);}',
 'authored-mod-overload':HEADER+'float mod(float a,int b){return a+float(b);}void main(){gl_FragColor=vec4(mod(0.25,2));}',
}
HX=r'''import mobile.backend.MobileShader as M;class MobileShaderTests {static function main():Void {var args=Sys.args(),out=args.shift();for(file in args)sys.io.File.saveContent(out+'/'+haxe.io.Path.withoutDirectory(file),M.program(sys.io.File.getContent(file),true));}}'''
def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--haxe',default=os.environ.get('HAXE','haxe'))
 parser.add_argument('--glslang',default=os.environ.get('GLSLANG_VALIDATOR','glslangValidator'))
 args=parser.parse_args()
 with tempfile.TemporaryDirectory(prefix='jslice-gles-regression-') as d:
  dest=Path(d);out=dest/'prepared';out.mkdir();paths=[]
  for n,s in CASES.items():p=dest/(n+'.frag');p.write_text(s);paths.append(p)
  for n in ['MobileShader','GlslCompat']:
   p=dest/'mobile/backend'/f'{n}.hx';p.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/'source/mobile/backend'/f'{n}.hx',p)
  (dest/'backend/codename').mkdir(parents=True)
  shutil.copy2(ROOT/'source/backend/codename/CodenameShaderSource.hx',dest/'backend/codename/CodenameShaderSource.hx')
  (dest/'backend/ClientPrefs.hx').write_text("package backend;class ClientPrefs{public static var data={mobileShaderPrecision:'High'};}")
  (dest/'import.hx').write_text('import backend.ClientPrefs;using StringTools;')
  (dest/'MobileShaderTests.hx').write_text(HX)
  subprocess.run([args.haxe,'-cp',str(dest),'-D','android','--run','MobileShaderTests',str(out),*[str(p) for p in paths]],check=True)
  for p in out.glob('*.frag'):subprocess.run([args.glslang,'-S','frag',str(p)],check=True)
  index=(out/'index.frag').read_text();assert 'values[0]' in index and 'values[k]' in index and 'int k=1;' in index
  assert 'const float fixedSize=2.0;' in (out/'constant.frag').read_text()
  vector=(out/'integer-vector.frag').read_text();assert 'coord/vec2(dims)' in vector and 'mod(coord.x,float(dims.x))' in vector
  swizzle=(out/'integer-swizzle.frag').read_text();assert 'coord/vec2(dims.xy)' in swizzle and 'coord.x/float(dims.y)' in swizzle and 'int index=dims.x-1;' in swizzle
  desktop=(out/'desktop-interface.frag').read_text()
  assert 'varying vec2 uv;' in desktop and 'gl_FragColor=texture2D(bitmap,uv)' in desktop
  assert 'in vec2 uv, out vec4 result' in (out/'desktop-parameters.frag').read_text()
  core=(out/'desktop-core.frag').read_text()
  assert 'varying vec2 uv;' in core and 'gl_FragColor=texture2D(bitmap,uv)' in core and 'layout(' not in core and '#version 330' not in core
  explicit=(out/'derivatives-explicit.frag').read_text()
  assert explicit.count('#extension')==1 and explicit.index('#extension')<explicit.index('precision highp')
  derivative=(out/'derivatives.frag').read_text()
  assert derivative.startswith('#version 100') and derivative.index('#extension')<derivative.index('precision highp')
  assert 'texture2D(bitmap,coord)' in (out/'texture-2d.frag').read_text()
  assert 'textureCube(sky,vec3(coord,1.0))' in (out/'texture-cube.frag').read_text()
  assert 'texture(1.0,coord)' in (out/'texture-authored.frag').read_text()
  assert 'mod(0.25,2)' in (out/'authored-mod-overload.frag').read_text()
  print(f'PASS: {len(CASES)} actual GLES compilation regressions; integer indexes, vector widths, authored overloads and constants preserved')
if __name__=='__main__':main()

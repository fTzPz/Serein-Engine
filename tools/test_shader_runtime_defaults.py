#!/usr/bin/env python3
"""Exercise real OpenFL/Flixel uniform reflection, defaults and program identity.

The pinned shader classes run without a graphics context; this is separate from
the EGL driver compilation/render checks in test_mobile_shader.py.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = [
    'shaders/ErrorHandledShader.hx', 'backend/codename/CodenameShaderSource.hx',
    'mobile/backend/MobileShader.hx', 'mobile/backend/GlslCompat.hx',
    'backend/RuntimeShaderCamera.hx', 'backend/RuntimeShaderFilter.hx',
]
HARNESS = r'''import shaders.ErrorHandledShader.ErrorHandledRuntimeShader;
import backend.codename.CodenameShaderSource;
import mobile.backend.MobileShader;
class ShaderRuntimeDefaults {
 static var checks=0;
 static function check(ok:Bool,message:String):Void {checks++;if(!ok)throw message;}
 static function values(shader:ErrorHandledRuntimeShader,name:String):Array<Dynamic> {
  var field:Dynamic=Reflect.field(shader.data,name);return field==null?null:field.value;
 }
 static function main():Void {
  var source='#pragma header\nuniform highp float gain = 0.25;\nuniform\tvec3\n tint = vec3(0.2, 0.4, 0.6);\nuniform mat3 basis = mat3(1.0);\nuniform ivec2 size = ivec2(3, 7);\nuniform bool enabled = true;\n/* uniform float ghost = 9.0; */\nvoid main(){gl_FragColor=vec4(tint*gain,enabled ? 1.0 : 0.0);}';
  var shader=new ErrorHandledRuntimeShader('fixture',source);
  check(values(shader,'gain')!=null && values(shader,'gain')[0]==0.25,'precision-qualified float is discovered by real OpenFL and retains default');
  check(values(shader,'tint')!=null && values(shader,'tint').join(',')=='0.2,0.4,0.6','tabs and newline uniform whitespace reflects correctly');
  check(values(shader,'basis').join(',')=='1,0,0,0,1,0,0,0,1','scalar matrix constructor becomes a column-major diagonal matrix');
  check(values(shader,'size').join(',')=='3,7' && Type.typeof(values(shader,'size')[0])==TInt,'integer vector defaults retain integer types');
  check(values(shader,'enabled')[0]==true,'boolean default is applied');
  check(Reflect.field(shader.data,'ghost')==null,'commented uniforms do not create OpenFL parameters');
  check(Reflect.field(shader.data,'float')==null,'precision qualifier cannot masquerade as the parameter type');
  check(shader.glFragmentSource.indexOf('uniform highp float gain')>=0,'GPU source retains explicit precision qualifier');
  var first=shader.glFragmentSource;
  backend.ClientPrefs.data.mobileShaderPrecision='Medium';
  var second=new ErrorHandledRuntimeShader('fixture',source);
  #if android
  check(first!=second.glFragmentSource,'OpenFL original source cache identity changes with the precision option');
  check(second.glFragmentSource.indexOf('gain = 0.25')<0,'uniform initializer is removed before GLES program assembly');
  check(MobileShader.source(second.glFragmentSource)==second.glFragmentSource,'source adaptation is idempotent');
  #else
  check(first==second.glFragmentSource,'desktop source identity is independent of mobile precision');
  #end
  var defaults=CodenameShaderSource.defaults('// uniform float fake=2.0;\nuniform bvec3 bits=bvec3(true,false,true);\nuniform vec4 splat=vec4(0.5);\nuniform vec3 invalid=vec3(1.0,2.0);\nuniform float formula=sin(1.0);\nuniform float huge=1e999;');
  check(!defaults.exists('fake') && !defaults.exists('formula') && !defaults.exists('huge'),'comments, expressions and non-finite constants are not invented as literal defaults');
  check(defaults['bits'].join(',')=='true,false,true','boolean vector components retain booleans');
  check(defaults['splat'].join(',')=='0.5,0.5,0.5,0.5','vector scalar constructor splats all components');
  check(!defaults.exists('invalid'),'invalid constructor component count is not applied');
  var example='/*\n#version 330\n*/\nvoid main(){}';
  check(CodenameShaderSource.program(example)==example,'commented version directive is not moved into executable shader source');
  var es=CodenameShaderSource.prepare('#version 100\nuniform lowp float opacity=0.5;',null,true);
  check(es.indexOf('#version 100')==0 && es.indexOf('uniform lowp float opacity;')>=0,'explicit ES version and uniform precision survive adaptation');
  var helperSource='#pragma header\nvoid main(){vec2 uv=getCamPos(openfl_TextureCoordv);gl_FragColor=textureCam(bitmap,uv)*map(0.5,0.0,1.0,0.0,1.0);}';
  var helper=CodenameShaderSource.fragmentHelpers(helperSource);
  check(helper.indexOf('uniform vec4 _camSize;')>=0 && helper.indexOf('vec2 camToOg(')>=0,'Codename camera helpers carry the pixel-rectangle uniform and inverse mapping');
  check(CodenameShaderSource.fragmentHelpers(helper)==helper,'helper injection is idempotent after parameter reflection and reload');
  var own='#pragma header\nfloat map(float a,float b,float c,float d,float e){return a;}\nvoid main(){gl_FragColor=vec4(map(1.0,0.0,1.0,0.0,1.0));}';
  check(CodenameShaderSource.fragmentHelpers(own)==own,'authored helper implementations are preserved');
  var commentOnly='#pragma header\n// getCamPos(uv);textureCam(bitmap,uv);\nvoid main(){gl_FragColor=vec4(1.0);}';
  check(CodenameShaderSource.fragmentHelpers(commentOnly)==commentOnly,'comments never request injected helpers');
  var runtimeHelper=new ErrorHandledRuntimeShader('camera',helperSource);
  check(Reflect.field(runtimeHelper.data,'_camSize')!=null && runtimeHelper.glFragmentSource.indexOf('vec4 textureCam(')>=0,'actual runtime constructor receives helpers and reflects their camera uniform');
  Sys.println('RESULT: '+checks+' real OpenFL/Flixel shader reflection/default checks passed ('+#if android 'android' #else 'desktop' #end+'); no GPU in this suite.');
 }
}'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='serein-uniforms-') as directory:
        dest = Path(directory)
        for name in PRODUCTION:
            path = dest / name
            path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / 'source' / name, path)
        (dest / 'backend/ClientPrefs.hx').write_text("package backend;class ClientPrefs {public static var data={shaders:true,mobileShaderPrecision:'High'};}")
        (dest / 'import.hx').write_text('import backend.ClientPrefs;import sys.FileSystem;import sys.io.File;import flixel.system.FlxAssets.FlxShader;using StringTools;')
        (dest / 'ShaderRuntimeDefaults.hx').write_text(HARNESS)
        for platform in ('desktop', 'android'):
            command = [args.haxe, '-cp', str(dest), '-lib', 'openfl', '-lib', 'lime', '-lib', 'flixel', '-lib', 'flixel-addons']
            if platform == 'android':
                command += ['-D', 'android']
            subprocess.run(command + ['--run', 'ShaderRuntimeDefaults'], cwd=ROOT, check=True, timeout=60)


if __name__ == '__main__':
    main()

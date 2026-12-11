#!/usr/bin/env python3
"""Render production-adapted shader fixtures on a strict GLES 2 driver.

Real pinned OpenFL/Flixel classes expand pragma headers and reflect uniforms.
The production ErrorHandledRuntimeShader supplies the parameter default values;
MobileShader.program supplies final GLSL. Only ClientPrefs is a small adapter.
The standard pinned OpenFL full-precision prefix is supplied as compiler input,
then a real EGL/GLES driver compiles, links, renders and reads a fixture pixel.
This does not start the game or claim Android hardware/GPU compatibility.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from serein_gles_probe import GLESProbe

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = [
    'shaders/ErrorHandledShader.hx', 'backend/codename/CodenameShaderSource.hx',
    'mobile/backend/MobileShader.hx', 'mobile/backend/GlslCompat.hx',
    'backend/RuntimeShaderCamera.hx', 'backend/RuntimeShaderFilter.hx',
]

CASES = [
    {
        'name': 'ordered-global-initializers',
        'fragment': '''#version 120
#pragma header
uniform highp vec2 offset = vec2(0.25, 0.5);
vec2 dynamicOffset = offset;
vec3 pixelColor = vec3(dynamicOffset, 0.75);
void main() { gl_FragColor = vec4(pixelColor, 1.0); }
''',
        'expected_pixel': [64, 128, 191, 255],
    },
    {
        'name': 'aliased-main-global-initializer',
        'fragment': '''#version 110
#pragma header
#define mainImage main
uniform vec3 tone = vec3(0.125, 0.5, 0.875);
vec3 pixelColor = tone;
void mainImage(void) { gl_FragColor = vec4(pixelColor, 1.0); }
''',
        'expected_pixel': [32, 128, 223, 255],
    },
    {
        'name': 'scalar-and-integer-casts',
        'fragment': '''#pragma header
uniform int quality = 4;
uniform float amount = 0.5;
void main() {
    float value = 0;
    value = 1;
    value = (1-value)*amount;
    float fraction = 1.0/quality;
    gl_FragColor = vec4(fraction, amount, value, 1.0);
}
''',
        'expected_pixel': [64, 128, 0, 255],
    },
    {
        'name': 'integer-vector-and-swizzle-casts',
        'fragment': '''#pragma header
uniform ivec2 dimensions = ivec2(2, 4);
void main() {
    float values[2]; values[0] = 0.25; values[1] = 0.75;
    int index = dimensions.x-1;
    vec2 pixel = vec2(1.0, 2.0);
    vec2 normalized = (pixel/dimensions + pixel/dimensions.xy)*0.5;
    float remainder = mod(5.0, dimensions.x);
    gl_FragColor = vec4(normalized, remainder*values[index], 1.0);
}
''',
        'expected_pixel': [128, 128, 191, 255],
    },
    {
        'name': 'float-indexed-compound-assignment',
        'fragment': '''#pragma header
const int samples = 2;
void main() {
    vec3 averaged = vec3(0.5, 1.0, 0.75);
    int channel = 0;
    averaged[channel] /= samples;
    channel += 1;
    averaged[channel] /= samples;
    gl_FragColor = vec4(averaged, 1.0);
}
''',
        'expected_pixel': [64, 128, 191, 255],
    },
    {
        'name': 'qualified-and-multiline-defaults',
        'fragment': '''#version 120
#pragma header
uniform highp float gain = 0.5;
uniform\tvec3
  tint = vec3(0.25, 0.5, 0.75);
uniform bool enabled = true;
/* uniform float ghost = 9.0; */
void main() { gl_FragColor = vec4(tint*gain, enabled ? 1.0 : 0.0); }
''',
        'expected_pixel': [32, 64, 96, 255],
    },
    {
        'name': 'matrix-diagonal-default',
        'fragment': '''#pragma header
uniform mat3 basis = mat3(0.5);
uniform vec3 tone = vec3(0.25, 0.5, 0.75);
void main() { gl_FragColor = vec4(basis*tone, 1.0); }
''',
        'expected_pixel': [32, 64, 96, 255],
    },
    {
        'name': 'integer-and-boolean-vector-defaults',
        'fragment': '''#pragma header
uniform ivec2 counters = ivec2(2, 4);
uniform bvec2 enabled = bvec2(true, false);
void main() {
    vec3 color = vec3(float(counters.x)/4.0, float(counters.y)/4.0, enabled.y ? 1.0 : 0.25);
    gl_FragColor = vec4(color, enabled.x ? 1.0 : 0.0);
}
''',
        'expected_pixel': [128, 255, 64, 255],
    },
    {
        'name': 'openfl-texture-and-default-opacity',
        'fragment': '''#version 100
#pragma header
uniform float opacity = 0.5;
void main() { gl_FragColor = flixel_texture2D(bitmap, openfl_TextureCoordv)*opacity; }
''',
        'texture_pixel': [64, 128, 192, 255],
        'expected_pixel': [32, 64, 96, 128],
    },
    {
        'name': 'commented-version-and-active-es-version',
        'fragment': '''/*
#version 330
*/
#version 100
#pragma header
uniform vec4 tint = vec4(0.25, 0.5, 0.75, 1.0);
void main() { gl_FragColor = tint; }
''',
        'expected_pixel': [64, 128, 191, 255],
    },
    {
        'name': 'matching-stage-varying-precision',
        'vertex': '''#version 100
attribute vec4 openfl_Position;
uniform mat4 openfl_Matrix;
uniform highp vec4 vertexColor = vec4(0.5, 0.25, 0.75, 1.0);
varying vec4 sharedTint;
void main() { sharedTint = vertexColor; gl_Position = openfl_Matrix*openfl_Position; }
''',
        'fragment': '''#version 100
varying vec4 sharedTint;
void main() { gl_FragColor = sharedTint; }
''',
        'expected_pixel': [128, 64, 191, 255],
    },
    {
        'name': 'unsupported-desktop-330-rejected',
        'fragment': '''#version 330
#pragma header
void main() { gl_FragColor = vec4(1.0); }
''',
        'expectation': 'compile_failure',
    },
    {
        'name': 'incompatible-stage-varyings-rejected',
        'vertex': '''#version 100
attribute vec4 openfl_Position;
uniform mat4 openfl_Matrix;
varying vec2 sharedTint;
void main() { sharedTint = vec2(0.25, 0.5); gl_Position = openfl_Matrix*openfl_Position; }
''',
        'fragment': '''#version 100
varying vec3 sharedTint;
void main() { gl_FragColor = vec4(sharedTint, 1.0); }
''',
        'expectation': 'link_failure',
    },
]

HARNESS = r'''import shaders.ErrorHandledShader.ErrorHandledRuntimeShader;
import backend.codename.CodenameShaderSource;
import mobile.backend.MobileShader;
class ShaderGpuPrograms {
 static function main():Void {
  var args=Sys.args(),fixtures:Array<Dynamic>=haxe.Json.parse(sys.io.File.getContent(args[0]));
  var out=args[1],programs:Array<Dynamic>=[];
  // This is the full-precision non-HTML5 prefix of the pinned OpenFL Shader.
  var prefix='#ifdef GL_ES\n#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\n#else\nprecision mediump float;\n#endif\n#endif\n\n';
  for (precision in ['High','Medium']) {
   backend.ClientPrefs.data.mobileShaderPrecision=precision;
   for (fixture in fixtures) {
    var vertex:Null<String>=Reflect.field(fixture,'vertex');
    var shader=new ErrorHandledRuntimeShader(fixture.name,fixture.fragment,vertex);
    var names:Map<String,Bool>=[];
    for (source in [cast(fixture.fragment,String),vertex])
     for (name in CodenameShaderSource.defaults(source).keys()) names.set(name,true);
    var parameters:Dynamic={};
    for (name in names.keys()) {
     var field:Dynamic=Reflect.field(shader.data,name);
     if (field==null || field.value==null) throw 'Missing reflected runtime default: '+fixture.name+'/'+name;
     Reflect.setField(parameters,name,field.value);
    }
    var stem=fixture.name+'-'+precision.toLowerCase();
    sys.io.File.saveContent(out+'/'+stem+'.vert',MobileShader.program(prefix+shader.glVertexSource,false));
    sys.io.File.saveContent(out+'/'+stem+'.frag',MobileShader.program(prefix+shader.glFragmentSource,true));
    programs.push({name:fixture.name,precision:precision,stem:stem,parameters:parameters});
   }
  }
  sys.io.File.saveContent(out+'/programs.json',haxe.Json.stringify(programs,null,'  '));
 }
}'''


def create_programs(haxe, output):
    output.mkdir(parents=True, exist_ok=True)
    fixtures = output/'fixtures.json'
    fixtures.write_text(json.dumps(CASES, indent=2) + '\n')
    with tempfile.TemporaryDirectory(prefix='serein-gles-programs-') as directory:
        dest = Path(directory)
        for name in PRODUCTION:
            target = dest/name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT/'source'/name, target)
        (dest/'backend/ClientPrefs.hx').write_text(
            "package backend;class ClientPrefs {public static var data={shaders:true,mobileShaderPrecision:'High'};}")
        (dest/'import.hx').write_text(
            'import backend.ClientPrefs;import sys.FileSystem;import sys.io.File;import flixel.system.FlxAssets.FlxShader;using StringTools;')
        (dest/'ShaderGpuPrograms.hx').write_text(HARNESS)
        command = [haxe, '-cp', str(dest), '-lib', 'openfl', '-lib', 'lime', '-lib', 'flixel',
                   '-lib', 'flixel-addons', '-D', 'android', '--run', 'ShaderGpuPrograms', str(fixtures), str(output)]
        subprocess.run(command, cwd=ROOT, check=True, timeout=90)
    return json.loads((output/'programs.json').read_text())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    parser.add_argument('--output-dir', type=Path, default=ROOT/'validation/graphics-build20006/gles-inputs')
    args = parser.parse_args()
    output = args.output_dir.resolve()
    os.environ.setdefault('MESA_GLES_VERSION_OVERRIDE', '2.0')
    programs = create_programs(args.haxe, output)
    by_name = {case['name']: case for case in CASES}
    results = []
    with GLESProbe(client_version=2) as probe:
        if not probe.driver['gl_version'].startswith('OpenGL ES 2.'):
            raise RuntimeError('A strict GLES 2 context is required: ' + probe.driver['gl_version'])
        for program in programs:
            case = by_name[program['name']]
            expectation = case.get('expectation', 'render')
            result = probe.probe(output/(program['stem']+'.vert'), output/(program['stem']+'.frag'),
                                 render=expectation == 'render', uniforms=program['parameters'],
                                 texture_pixel=case.get('texture_pixel', [255,255,255,255]),
                                 expected_pixel=case.get('expected_pixel'), tolerance=2)
            if expectation == 'compile_failure':
                passed = not result['fragment']['compiled'] and not result['linked']
            elif expectation == 'link_failure':
                passed = result['vertex']['compiled'] and result['fragment']['compiled'] and not result['linked']
            else:
                passed = result['passed']
            results.append({'name': program['name'], 'precision': program['precision'],
                            'expectation': expectation, 'passed': passed,
                            'runtime_uniform_defaults': program['parameters'], 'driver_result': result})
            print(('PASS' if passed else 'FAIL') + ': ' + program['stem'] + ' (' + expectation + ')', flush=True)
            if not passed:
                print(json.dumps(result, indent=2), flush=True)
    report = {
        'scope': 'Production adapter + real OpenFL reflection/headers + EGL software GLES 2 fixture pixels',
        'production_sha256': {name: hashlib.sha256((ROOT/'source'/name).read_bytes()).hexdigest() for name in PRODUCTION},
        'physical_android_device_tested': False,
        'game_frame_rendered': False,
        'cases': results,
        'passed': all(result['passed'] for result in results),
    }
    (output.parent/'gles-driver-validation.json').write_text(json.dumps(report, indent=2) + '\n')
    failures = sum(not result['passed'] for result in results)
    renders = sum(result['expectation'] == 'render' for result in results)
    print(f'RESULT: {len(results)} GLES 2 driver checks, {renders} rendered fixture pixels, {failures} failures; software driver, no physical Android device.')
    return 1 if failures else 0


if __name__ == '__main__':
    raise SystemExit(main())

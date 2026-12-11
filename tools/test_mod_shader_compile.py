#!/usr/bin/env python3
"""Compile unchanged runtime shader assets with actual pinned Flixel headers.

The production Codename/Mobile adapters and ErrorHandledRuntimeShader expand
pragma headers. Desktop GLSL 120 and Android GLES source are checked by glslang.
Pass standalone Flixel fragment/vertex files, not another renderer's include
templates. This is syntax validation, not GPU rendering or an Android run.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRODUCTION = [
    'backend/codename/CodenameShaderSource.hx', 'mobile/backend/MobileShader.hx',
    'mobile/backend/GlslCompat.hx', 'shaders/ErrorHandledShader.hx',
    'backend/RuntimeShaderCamera.hx', 'backend/RuntimeShaderFilter.hx',
]
HX = r'''import backend.codename.CodenameShaderSource as C;
import mobile.backend.MobileShader as M;
import shaders.ErrorHandledShader.ErrorHandledRuntimeShader;
class ShaderCompile {
 static function main():Void {
  var args=Sys.args(),out=args.shift(),dialect=args.shift(),index=0;
  var prefix='#ifdef GL_ES\n#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\n#else\nprecision mediump float;\n#endif\n#endif\n\n';
  for(path in args) {
   var source=sys.io.File.getContent(path);
   if(dialect=='codename')source=C.prepare(source,null,#if android true #else false #end);
   var fragment=haxe.io.Path.extension(path)=='frag';
   var shader=new ErrorHandledRuntimeShader(path,fragment?source:null,fragment?null:source);
   var program=M.program(prefix+(fragment?shader.glFragmentSource:shader.glVertexSource),fragment);
   sys.io.File.saveContent(out+'/'+index+'-'+haxe.io.Path.withoutDirectory(path),program);
   sys.io.File.saveContent(out+'/'+index+'-companion.'+(fragment?'vert':'frag'),
    M.program(prefix+(fragment?shader.glVertexSource:shader.glFragmentSource),!fragment));
   index++;
  }
 }
}'''


def run(args, output):
    dialect = getattr(args, 'dialect', 'codename')
    paths = [path.resolve() for path in args.paths]
    for path in paths:
        if path.suffix not in ('.frag', '.vert') or not path.is_file():
            raise SystemExit('Expected an existing .frag or .vert file: ' + str(path))
    records = []
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='serein-shader-compile-') as directory:
        dest = Path(directory)
        for name in PRODUCTION:
            target = dest / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / 'source' / name, target)
        (dest / 'backend/ClientPrefs.hx').write_text(
            "package backend;class ClientPrefs {public static var data={shaders:true,mobileShaderPrecision:'High'};}")
        (dest / 'import.hx').write_text(
            'import backend.ClientPrefs;import sys.FileSystem;import sys.io.File;import flixel.system.FlxAssets.FlxShader;using StringTools;')
        (dest / 'ShaderCompile.hx').write_text(HX)
        for profile in ('desktop', 'android'):
            prepared = output / profile
            prepared.mkdir(exist_ok=True)
            command = [args.haxe, '-cp', str(dest), '-lib', 'openfl', '-lib', 'lime', '-lib', 'flixel', '-lib', 'flixel-addons']
            if profile == 'android':
                command += ['-D', 'android']
            subprocess.run(command + ['--run', 'ShaderCompile', str(prepared), dialect, *map(str, paths)], check=True, timeout=90)
            for index, source in enumerate(paths):
                program = prepared / f'{index}-{source.name}'
                companion = prepared / f'{index}-companion.{"vert" if source.suffix == ".frag" else "frag"}'
                result = subprocess.run([args.glslang, '-S', source.suffix[1:], str(program)], text=True,
                                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
                records.append({
                    'source': str(source.relative_to(ROOT)) if source.is_relative_to(ROOT) else str(source),
                    'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                    'profile': profile, 'dialect': dialect, 'stage': source.suffix[1:], 'prepared': str(program),
                    'prepared_sha256': hashlib.sha256(program.read_bytes()).hexdigest(),
                    'companion': str(companion), 'companion_sha256': hashlib.sha256(companion.read_bytes()).hexdigest(),
                    'exit_code': result.returncode, 'status': 'pass' if result.returncode == 0 else 'fail',
                    'diagnostics': result.stdout,
                })
                if result.returncode:
                    print(profile, source, result.stdout, flush=True)
    failures = [record for record in records if record['status'] == 'fail']
    report = {
        'scope': 'Real pinned OpenFL/Flixel pragma expansion, production adapters, glslang syntax validation; no GPU/device run',
        'dialect': dialect,
        'passed': len(records) - len(failures), 'failed': len(failures),
        'source_inputs': {name: hashlib.sha256((ROOT / 'source' / name).read_bytes()).hexdigest() for name in PRODUCTION},
        'programs': records,
    }
    (output / 'results.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(f"RESULT: {report['passed']} / {len(records)} real shader stages compiled; {len(failures)} failures.", flush=True)
    return bool(failures)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('paths', type=Path, nargs='+')
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    parser.add_argument('--glslang', default=os.environ.get('GLSLANG_VALIDATOR', 'glslangValidator'))
    parser.add_argument('--output-dir', type=Path)
    parser.add_argument('--dialect', choices=['codename', 'psych'], default='codename')
    args = parser.parse_args()
    if args.output_dir:
        return run(args, args.output_dir.resolve())
    with tempfile.TemporaryDirectory(prefix='serein-shader-results-') as directory:
        return run(args, Path(directory))


if __name__ == '__main__':
    raise SystemExit(main())

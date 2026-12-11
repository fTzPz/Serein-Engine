#!/usr/bin/env python3
"""Validate the bundled standalone runtime shaders through real adapters.

Renderer-specific include templates are not standalone OpenFL shader stages.
This bounded set follows the engine/standard/shared runtime shader directories,
plus the supplied Foxlite vertex shader. Every selected stage must compile via
the Codename adapter on desktop GLSL and Android GLES. The fragment shaders
must also compile through the raw Psych runtime path. Actual Android
source/companion pairs must compile and link on a strict GLES 2 driver. This
gate does not draw the effects or claim rendering on an Android device.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

from serein_gles_probe import GLESProbe

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--haxe', default=os.environ.get('HAXE', 'haxe'))
    parser.add_argument('--glslang', default=os.environ.get('GLSLANG_VALIDATOR', 'glslangValidator'))
    parser.add_argument('--output-dir', type=Path, default=ROOT/'validation/graphics-build20006/bundled-shaders')
    args = parser.parse_args()
    paths = sorted({path for directory in ('assets/shaders', 'assets/shaders/engine', 'assets/shared/shaders')
                    for path in (ROOT/directory).glob('*.frag')})
    fragments = list(paths)
    vertex = ROOT/'assets/shaders/foxlite/flixel_sprite.vert'
    if vertex.is_file():
        paths.append(vertex)
    if not paths:
        raise SystemExit('No bundled standalone runtime shaders found')
    print(f'Validating {len(paths)} bundled runtime stages on desktop and Android', flush=True)
    output = args.output_dir.resolve()
    command = [sys.executable, str(ROOT/'tools/test_mod_shader_compile.py'), '--haxe', args.haxe,
               '--glslang', args.glslang, '--output-dir', str(output), *map(str, paths)]
    result = subprocess.run(command, cwd=ROOT)
    if result.returncode:
        return result.returncode
    psych_output = output.with_name(output.name + '-psych')
    psych_command = [sys.executable, str(ROOT/'tools/test_mod_shader_compile.py'), '--haxe', args.haxe,
                     '--glslang', args.glslang, '--dialect', 'psych', '--output-dir', str(psych_output),
                     *map(str, fragments)]
    print(f'Validating {len(fragments)} bundled fragments through the Psych runtime path', flush=True)
    psych_result = subprocess.run(psych_command, cwd=ROOT)
    if psych_result.returncode:
        return psych_result.returncode
    compiled = json.loads((output/'results.json').read_text())
    android = [record for record in compiled['programs'] if record['profile'] == 'android']
    if len(android) != len(paths):
        raise RuntimeError('The Android stage report does not cover every selected runtime shader')
    os.environ.setdefault('EGL_PLATFORM', 'surfaceless')
    os.environ.setdefault('LIBGL_ALWAYS_SOFTWARE', '1')
    os.environ.setdefault('MESA_GLES_VERSION_OVERRIDE', '2.0')
    pairs = []
    with GLESProbe(client_version=2) as probe:
        if not probe.driver['gl_version'].startswith('OpenGL ES 2.'):
            raise RuntimeError('A strict GLES 2 context is required: ' + probe.driver['gl_version'])
        for record in android:
            selected, companion = Path(record['prepared']), Path(record['companion'])
            if hashlib.sha256(selected.read_bytes()).hexdigest() != record['prepared_sha256']:
                raise RuntimeError('Prepared shader changed after syntax validation: ' + str(selected))
            if hashlib.sha256(companion.read_bytes()).hexdigest() != record['companion_sha256']:
                raise RuntimeError('Companion shader changed after generation: ' + str(companion))
            vertex, fragment = (companion, selected) if record['stage'] == 'frag' else (selected, companion)
            linked = probe.probe(vertex, fragment)
            pairs.append({'source': record['source'], 'source_sha256': record['source_sha256'],
                          'passed': linked['passed'], 'driver_result': linked})
            print(('PASS' if linked['passed'] else 'FAIL') + ': GLES 2 program link ' + record['source'], flush=True)
            if not linked['passed']:
                print(json.dumps(linked, indent=2), flush=True)
    failures = sum(not pair['passed'] for pair in pairs)
    report = {
        'scope': 'Bundled runtime shader pairs with real OpenFL companion stages; strict software GLES 2 compile and link',
        'codename_syntax_report': str(output/'results.json'),
        'psych_syntax_report': str(psych_output/'results.json'),
        'physical_android_device_tested': False, 'effects_rendered': False,
        'passed': len(pairs)-failures, 'failed': failures, 'programs': pairs,
    }
    (output/'gles-links.json').write_text(json.dumps(report, indent=2) + '\n')
    print(f"RESULT: {report['passed']} / {len(pairs)} actual GLES 2 programs linked; {failures} failures; no effect rendering or device test.", flush=True)
    return 1 if failures else 0


if __name__ == '__main__':
    raise SystemExit(main())

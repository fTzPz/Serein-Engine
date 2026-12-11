#!/usr/bin/env python3
"""Stage the successfully linked Windows EXE and its verified local runtime."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
from record_build_inputs import source_inputs
from stage_current_assets import stage as stage_assets
from stage_codename_resources import stage as stage_codename
from windows_config import ROOT, app_config
from windows_paths import normalize as normalize_paths
from windows_plugins import stage as stage_plugins


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def stage(destination):
    exe = ROOT / 'export/release/windows/obj/ApplicationMain.exe'
    proof = json.loads((ROOT / 'validation/jslice-windows-success.json').read_text())
    if proof['source_sha256'] != source_inputs()['sha256'] or proof['output_sha256'] != sha(exe):
        raise RuntimeError('Windows EXE does not match the current source and successful native link')
    original = ROOT / 'export/release/windows/bin'
    if destination != original:
        shutil.copytree(original, destination, dirs_exist_ok=True)
    destination.mkdir(parents=True, exist_ok=True)
    shutil.copy2(exe, destination / (app_config()['file'] + '.exe'))
    lime = Path((ROOT / '.haxelib/lime/.dev').read_text().strip())
    shutil.copy2(lime / 'ndll/Windows64/lime.ndll', destination / 'lime.ndll')
    mingw = Path(os.environ['MINGW_ROOT'])
    for name in ('libstdc++-6.dll', 'libgcc_s_seh-1.dll', 'libwinpthread-1.dll'):
        candidates = sorted(mingw.rglob(name))
        if not candidates:
            raise FileNotFoundError('Compiler runtime is absent: ' + name)
        shutil.copy2(candidates[0], destination / name)
    stage_assets(destination, 'windows')
    stage_codename(destination)
    stage_plugins(destination)
    for name in ('LICENSE', 'LICENSE_Plus.md', 'LICENSE_Psych.md', 'PLUS_LICENSE'):
        if (ROOT / name).is_file():
            shutil.copy2(ROOT / name, destination / name)
    licenses = destination / 'licenses'
    licenses.mkdir(exist_ok=True)
    for name, target in (('SScript-7.7.0', 'SScript-7.7.0.txt'), ('hscript-improved', 'hscript-improved.txt')):
        shutil.copy2(ROOT / 'vendor' / name / 'LICENSE', licenses / target)
    for name, spec in json.loads((ROOT / 'tools/dependency-lock.json').read_text()).items():
        library = Path((ROOT / '.haxelib' / name.replace('.', ',') / '.dev').read_text().strip())
        if spec['source_subdir'] != '.':
            library = library.parent
        for pattern in ('LICENSE*', 'COPYING*'):
            for license_file in library.glob(pattern):
                if license_file.is_file():
                    shutil.copy2(license_file, licenses / (name + '-' + license_file.name))
    for name, target in (('gcc-mingw-w64-x86-64-posix-runtime', 'MinGW-GCC-runtime-copyright.txt'),
                         ('mingw-w64-common', 'MinGW-w64-copyright.txt')):
        shutil.copy2(mingw / 'share/doc' / name / 'copyright', licenses / target)
    paths_report = normalize_paths(destination)
    report = {'status': 'staged', 'source_sha256': proof['source_sha256'],
              'exe_sha256': proof['output_sha256'], 'destination': str(destination),
              'application': app_config(), 'windows_paths': paths_report, 'windows_execution_tested': False}
    (ROOT / 'validation/windows-staging.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', type=Path, default=ROOT / 'export/release/windows/bin')
    args = parser.parse_args()
    stage(args.output.resolve())

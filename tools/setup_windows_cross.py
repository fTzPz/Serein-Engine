#!/usr/bin/env python3
"""Install a pinned Linux-to-Windows compiler locally, without sudo or apt changes."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tarfile
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
LOCK = json.loads((ROOT / 'tools/windows-cross-toolchain-lock.json').read_text())


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def download(url, path, size, sha256):
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.is_file() or path.stat().st_size != size or digest(path) != sha256:
        temporary = path.with_suffix(path.suffix + '.partial')
        with urllib.request.urlopen(url, timeout=120) as source, temporary.open('wb') as output:
            while block := source.read(1024 * 1024):
                output.write(block)
        if temporary.stat().st_size != size or digest(temporary) != sha256:
            raise RuntimeError('Downloaded package does not match its lock: ' + url)
        temporary.replace(path)
    return path


def install(toolchain):
    for name in ('haxe', 'neko'):
        spec = LOCK[name]
        archive = download(spec['url'], toolchain / 'downloads' / Path(spec['url']).name,
                           spec['bytes'], spec['sha256'])
        destination = toolchain / (name + '-' + spec['version'])
        marker = destination / '.serein-archive-sha256'
        if not marker.is_file() or marker.read_text().strip() != spec['sha256']:
            destination.mkdir(parents=True, exist_ok=True)
            with tarfile.open(archive) as package:
                package.extractall(destination, filter='data')
            marker.write_text(spec['sha256'] + '\n')
        if name == 'haxe':
            candidates = [p for p in destination.glob('*/haxe') if p.is_file()]
            if len(candidates) != 1:
                raise RuntimeError('Unexpected layout in the official Haxe archive')
            for item in ('haxe', 'haxelib', 'std'):
                target = destination / item
                if not target.exists():
                    target.symlink_to((candidates[0].parent / item).relative_to(destination))
    mingw = LOCK['mingw']
    for spec in mingw['packages'].values():
        archive = download(mingw['repository'] + spec['Filename'],
                           toolchain / 'windows-mingw/downloads' / Path(spec['Filename']).name,
                           int(spec['Size']), spec['SHA256'])
        subprocess.run(['dpkg-deb', '-x', str(archive), str(toolchain / 'windows-mingw/system')], check=True)
        print('Verified and extracted ' + spec['Package'], flush=True)


def verify(toolchain):
    haxe = toolchain / 'haxe-4.3.7/haxe'
    neko = toolchain / 'neko-2.4.1/neko-2.4.1-linux64/neko'
    compiler = toolchain / 'windows-mingw/system/usr/bin/x86_64-w64-mingw32-g++-posix'
    env = os.environ.copy()
    env['LD_LIBRARY_PATH'] = str(neko.parent) + (':' + env['LD_LIBRARY_PATH'] if env.get('LD_LIBRARY_PATH') else '')
    versions = {
        'haxe': subprocess.check_output([str(haxe), '--version'], text=True, env=env).strip(),
        'neko': subprocess.check_output([str(neko), '-version'], text=True, env=env).strip(),
        'mingw': subprocess.check_output([str(compiler), '-dumpfullversion'], text=True, env=env).strip(),
    }
    if versions != {'haxe': '4.3.7', 'neko': '2.4.1', 'mingw': '13-posix'}:
        raise RuntimeError('Unexpected installed compiler versions: ' + repr(versions))
    smoke = toolchain / 'windows-mingw/smoke'
    smoke.mkdir(parents=True, exist_ok=True)
    source = smoke / 'hello.cpp'
    source.write_text('#include <windows.h>\n#include <vector>\nint WINAPI WinMain(HINSTANCE,HINSTANCE,LPSTR,int) { std::vector<int> values{1,2,3}; return values.size()==3 ? 0 : 1; }\n')
    subprocess.run([str(compiler), '-O2', '-static', '-static-libgcc', '-static-libstdc++',
                    '-mwindows', str(source), '-o', str(smoke / 'hello.exe')], check=True, env=env)
    packages = {}
    for name, spec in LOCK['mingw']['packages'].items():
        archive = toolchain / 'windows-mingw/downloads' / Path(spec['Filename']).name
        if not archive.is_file() or archive.stat().st_size != int(spec['Size']) or digest(archive) != spec['SHA256']:
            raise RuntimeError('Pinned compiler package archive is absent or differs: ' + name)
        packages[name] = {'version': spec['Version'], 'bytes': int(spec['Size']), 'sha256': spec['SHA256']}
    report = {'versions': versions, 'compiler_sha256': digest(compiler),
              'verified_package_archives': packages,
              'smoke_compile_and_link': 'passed', 'smoke_exe_sha256': digest(smoke / 'hello.exe'),
              'windows_execution_tested': False,
              'lock_sha256': digest(ROOT / 'tools/windows-cross-toolchain-lock.json')}
    (ROOT / 'validation').mkdir(exist_ok=True)
    (ROOT / 'validation/windows-cross-toolchain.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--toolchain', type=Path, default=ROOT / '.toolchain')
    parser.add_argument('--verify-only', action='store_true')
    args = parser.parse_args()
    toolchain = args.toolchain.resolve()
    if not args.verify_only:
        install(toolchain)
    verify(toolchain)

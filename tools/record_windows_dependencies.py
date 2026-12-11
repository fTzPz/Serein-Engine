#!/usr/bin/env python3
"""Record the pinned dependency revisions and the small cross-build adaptations."""
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def record():
    lock = json.loads((ROOT / 'tools/dependency-lock.json').read_text())
    dependencies = {}
    native = {}
    native_paths = {
        'lime': ['ndll/Windows64/lime.ndll'],
        'linc_luajit': ['project/luajit/lib/MinGW/libluajit.a'],
        'hxvlc': ['project/vlc/lib/Windows/libvlc.dll', 'project/vlc/lib/Windows/libvlccore.dll',
                  'project/vlc/lib/Windows/libvlc.lib', 'project/vlc/lib/Windows/libvlccore.lib'],
    }
    for name, spec in lock.items():
        library = Path((ROOT / '.haxelib' / name.replace('.', ',') / '.dev').read_text().strip())
        repository = Path(subprocess.check_output(['git', 'rev-parse', '--show-toplevel'], cwd=library, text=True).strip())
        revision = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=repository, text=True).strip()
        if revision != spec['commit']:
            raise RuntimeError('Dependency commit differs from the lock: ' + name)
        changed = subprocess.check_output(['git', 'diff', '--name-only', 'HEAD'], cwd=repository, text=True).splitlines()
        changes = {}
        for relative in changed:
            target = repository / relative
            if not target.is_file():
                raise RuntimeError('Tracked dependency file is missing: ' + name + '/' + relative)
            original = subprocess.check_output(['git', 'show', 'HEAD:' + relative], cwd=repository)
            changes[relative] = {'upstream_sha256': hashlib.sha256(original).hexdigest(), 'build_sha256': sha(target)}
        dependencies[name] = {'url': spec['url'], 'commit': revision, 'version': spec['version'], 'tracked_adaptations': changes}
        for relative in native_paths.get(name, []):
            target = repository / relative
            native[name + '/' + relative] = {'bytes': target.stat().st_size, 'sha256': sha(target)}
    report = {'dependencies': dependencies, 'native_inputs': native,
              'cross_adaptation_script': 'tools/prepare_cross.py',
              'cross_adaptation_script_sha256': sha(ROOT / 'tools/prepare_cross.py')}
    report['sha256'] = hashlib.sha256(json.dumps(report, sort_keys=True, separators=(',', ':')).encode()).hexdigest()
    destination = ROOT / 'validation/windows-dependency-inputs.json'
    destination.write_text(json.dumps(report, indent=2) + '\n')
    print(report['sha256'])
    return report


if __name__ == '__main__':
    record()

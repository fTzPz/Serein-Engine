#!/usr/bin/env python3
"""Stage and verify the Windows runtime from the pinned hxvlc distribution."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inputs():
    hxvlc = Path((ROOT / '.haxelib/hxvlc/.dev').read_text().strip())
    selected = {}
    for source in sorted((hxvlc / 'project/vlc/lib/Windows').glob('*.dll')):
        selected[source.name] = (source, 'pinned hxvlc ' + source.relative_to(hxvlc).as_posix())
    for source in sorted((hxvlc / 'project/vlc/plugins/Windows').rglob('*.dll')):
        name = 'plugins/' + source.relative_to(hxvlc / 'project/vlc/plugins/Windows').as_posix()
        selected[name] = (source, 'pinned hxvlc ' + source.relative_to(hxvlc).as_posix())
    selected['plugins/alsoft.ini'] = (ROOT / 'alsoft.txt', 'alsoft.txt')
    cache = hxvlc / 'project/vlc/plugins/Windows/plugins.dat'
    selected['plugins/plugins.dat'] = (cache, 'pinned hxvlc ' + cache.relative_to(hxvlc).as_posix())
    if not {'libvlc.dll', 'libvlccore.dll', 'plugins/text_renderer/libfreetype_plugin.dll'} <= selected.keys():
        raise RuntimeError('The pinned hxvlc package lacks its Windows runtime or subtitle renderer')
    metadata = {'hxvlc_pin': json.loads((ROOT / 'tools/dependency-lock.json').read_text())['hxvlc']}
    return selected, metadata


def stage(folder):
    selected, _ = inputs()
    for name, (source, _) in selected.items():
        destination = folder / name
        if not destination.is_file() or sha(destination) != sha(source):
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, destination)


def verify(folder):
    selected, metadata = inputs()
    errors, files = [], {}
    for name, (source, origin) in selected.items():
        expected = {'source': origin, 'bytes': source.stat().st_size, 'sha256': sha(source)}
        files[name] = expected
        destination = folder / name
        if not destination.is_file():
            errors.append({'path': name, 'reason': 'missing'})
        elif destination.stat().st_size != expected['bytes'] or sha(destination) != expected['sha256']:
            errors.append({'path': name, 'reason': 'different bytes'})
    unexpected = [p.relative_to(folder).as_posix() for p in (folder / 'plugins').rglob('*.dll')
                  if p.relative_to(folder).as_posix() not in selected]
    errors += [{'path': name, 'reason': 'not in selected plugin inputs'} for name in unexpected]
    return {'status': 'passed' if not errors else 'failed', 'all_match': not errors,
            'scope': 'Pinned hxvlc Windows runtime, its matching plugin cache, and the Serein OpenAL configuration',
            **metadata, 'runtime_files_checked': len(files), 'files': files, 'errors': errors,
            'import_compatibility_report': 'validation/windows-verification.json', 'decoder_execution_tested': False}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('folder', type=Path)
    parser.add_argument('--output', type=Path, default=ROOT / 'validation/windows-plugins.json')
    args = parser.parse_args()
    result = verify(args.folder.resolve())
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({k: v for k, v in result.items() if k != 'files'}, indent=2))
    raise SystemExit(0 if result['status'] == 'passed' else 1)

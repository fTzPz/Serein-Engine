#!/usr/bin/env python3
"""Verify imported P-Slice bytes and their actual Windows destinations."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def runtime_path(source):
    for prefix, destination in [
        ('assets/base_game/', 'assets/'),
        ('assets/atsc_shared/', 'assets/shared/'),
        ('assets/secrets/', 'assets/shared/'),
        ('assets/translations/', 'assets/'),
        ('assets/week_assets/', 'assets/'),
        ('example_mods/', 'mods/'),
    ]:
        if source.startswith(prefix):
            return destination + source[len(prefix):]
    if source.startswith(('assets/shared/', 'assets/fonts/', 'assets/videos/')) or source == 'assets/readme.txt':
        return source
    return None


def priority(path):
    # Lime keeps the first declared asset when sources share a runtime key.
    for index, prefix in enumerate(['assets/fonts/', 'assets/shared/', 'assets/videos/',
                                   'assets/week_assets/', 'assets/readme.txt', 'assets/secrets/',
                                   'assets/translations/', 'assets/atsc_shared/', 'assets/base_game/']):
        if path.startswith(prefix):
            return index
    return -1


def verify(runtime):
    provenance = json.loads((ROOT / 'vendor/p-slice/asset-provenance.json').read_text())
    errors = []
    source_matches = runtime_matches = 0
    expected = {}
    for record in sorted(provenance['files'], key=lambda item: priority(item['source_path'])) + provenance['mods']:
        path = ROOT / record['source_path']
        if not path.is_file() or path.stat().st_size != record['bytes'] or digest(path) != record['sha256']:
            errors.append({'kind': 'source', 'path': record['source_path']})
        else:
            source_matches += 1
        destination = runtime_path(record['source_path'])
        if destination is not None:
            expected.setdefault(destination, record)
    for relative, record in expected.items():
        path = runtime / relative
        if not path.is_file() or path.stat().st_size != record['bytes'] or digest(path) != record['sha256']:
            errors.append({'kind': 'runtime', 'path': relative})
        else:
            runtime_matches += 1
    supplied = {r['source_path'].split('/')[3] for r in provenance['files']
                if r['source_path'].startswith('assets/base_game/songs/')}
    missing_songs = sorted(name for name in supplied if not (runtime / 'assets/songs' / name / 'Inst.ogg').is_file())
    required = ['assets/fonts', 'assets/shared', 'assets/songs', 'assets/videos', 'mods', 'plugins', 'manifest']
    required += ['assets/week' + str(i) for i in range(1, 8)] + ['assets/weekend1']
    missing_folders = [name for name in required if not (runtime / name).is_dir()]
    # Remixes are base assets; the release ships only the original mod template.
    mods_entries = sorted(path.name for path in (runtime / 'mods').iterdir()) if (runtime / 'mods').is_dir() else []
    source_mods_entries = sorted(path.name for path in (ROOT / 'example_mods').iterdir())
    for kind, entries in [('runtime', mods_entries), ('source', source_mods_entries)]:
        if entries != ['modTemplate.zip']:
            errors.append({'kind': 'mods_layout', 'location': kind, 'entries': entries})
    for path in [runtime / 'modsList.txt', ROOT / 'list.txt']:
        if not path.is_file() or path.read_text().strip():
            errors.append({'kind': 'mods_list', 'path': str(path)})
    if (runtime / 'assets/base_game').exists() or (runtime / 'assets/week_data').exists():
        errors.append({'kind': 'layout', 'path': 'unexpected extra asset nesting'})
    return {'original_p_slice_asset_files': provenance['asset_files'],
            'source_files_matched': source_matches,
            'runtime_files_matched': runtime_matches,
            'runtime_files_expected': len(expected),
            'original_song_folders': len(supplied),
            'missing_song_instrumentals': missing_songs,
            'missing_video_layout_folders': missing_folders,
            'mods_entries': mods_entries,
            'source_mods_entries': source_mods_entries,
            'all_match': not errors and not missing_songs and not missing_folders,
            'source_repository': provenance['repository'], 'source_commit': provenance['commit'],
            'source_note': provenance['source'], 'errors': errors}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('runtime', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    result = verify(args.runtime.resolve())
    rendered = json.dumps(result, indent=2) + '\n'
    if args.output:
        args.output.write_text(rendered)
    print(rendered)
    raise SystemExit(0 if result['all_match'] else 1)

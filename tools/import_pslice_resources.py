#!/usr/bin/env python3
"""Install verified P-Slice resources into Psych's source asset layout.

Lime flattens assets/base_game into assets in the Windows build. Character
atlases and week_data therefore need normalization before copying, rather than
an extra assets/base_game/week_data layer in the final game.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]


def destination(upstream):
    path = Path(upstream)
    if path.is_absolute() or '..' in path.parts or path.parts[0] != 'assets':
        raise ValueError('Invalid P-Slice asset path')
    relative = path.relative_to('assets').as_posix()
    for source, target in [
        ('base_game/week_data/', 'base_game/'),
        ('base_game/characters_pixel/', 'base_game/shared/images/characters/'),
        ('base_game/characters/', 'base_game/shared/images/characters/'),
    ]:
        if relative.startswith(source):
            relative = target + relative[len(source):]
            break
    return Path('assets') / relative


def install(original):
    provenance = json.loads((original / 'provenance.json').read_text())
    records = []
    # Verify the entire input before changing the project.
    for info in provenance['files']:
        source = original / info['upstream_path']
        if source.stat().st_size != info['bytes'] or hashlib.sha256(source.read_bytes()).hexdigest() != info['sha256']:
            raise ValueError('P-Slice input hash differs: ' + info['upstream_path'])
        records.append({**info, 'source_path': destination(info['upstream_path']).as_posix()})
    for info in records:
        target = ROOT / info['source_path']
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(original / info['upstream_path'], target)
    mods = []
    for name in ['modTemplate.zip']:
        source = original / 'mods' / name
        target = ROOT / 'example_mods' / name
        shutil.copyfile(source, target)
        mods.append({'source_path': target.relative_to(ROOT).as_posix(),
                     'bytes': target.stat().st_size,
                     'sha256': hashlib.sha256(target.read_bytes()).hexdigest()})
    result = {key: provenance[key] for key in ['repository', 'commit', 'source']}
    result.update({'asset_files': len(records), 'files': records, 'mods': mods,
                   'mods_policy': {'runtime_entries': ['modTemplate.zip'],
                                   'erect_location': 'assets/shared/data and assets/songs'},
                   'mapping': {'assets/base_game': 'assets', 'example_mods': 'mods',
                               'assets/atsc_shared': 'assets/shared'}})
    (ROOT / 'vendor/p-slice/asset-provenance.json').write_text(json.dumps(result, indent=2) + '\n')
    return {'original_asset_files_imported': len(records), 'original_mod_files_imported': len(mods),
            'normalized_character_atlases_and_week_data': True}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('original', type=Path, help='Recovered original P-Slice directory with provenance.json')
    args = parser.parse_args()
    print(json.dumps(install(args.original.resolve()), indent=2))

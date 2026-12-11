#!/usr/bin/env python3
"""Keep the first declared P-Slice asset when Lime copies duplicate destinations.

Lime's generated asset table uses declaration priority, but its copy step may
overwrite a shared file with a later base-game copy. Restore the same verified
source selected by the resource verifier before packaging the game.
"""
import argparse
import json
from pathlib import Path
import shutil
from verify_pslice_resources import ROOT, digest, priority, runtime_path


def stage(runtime):
    provenance = json.loads((ROOT / 'vendor/p-slice/asset-provenance.json').read_text())
    expected = {}
    for record in sorted(provenance['files'], key=lambda item: priority(item['source_path'])) + provenance['mods']:
        source = ROOT / record['source_path']
        if not source.is_file() or source.stat().st_size != record['bytes'] or digest(source) != record['sha256']:
            raise RuntimeError('P-Slice source hash differs: ' + record['source_path'])
        destination = runtime_path(record['source_path'])
        if destination is not None:
            expected.setdefault(destination, record)
    restored = 0
    for relative, record in expected.items():
        target = runtime / relative
        if not target.is_file() or target.stat().st_size != record['bytes'] or digest(target) != record['sha256']:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / record['source_path'], target)
            if target.stat().st_size != record['bytes'] or digest(target) != record['sha256']:
                raise RuntimeError('Staged P-Slice hash differs: ' + relative)
            restored += 1
    return {'verified_destinations': len(expected), 'restored_files': restored}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('runtime', type=Path)
    args = parser.parse_args()
    print(json.dumps(stage(args.runtime.resolve()), indent=2))

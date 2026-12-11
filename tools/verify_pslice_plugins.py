#!/usr/bin/env python3
"""Compare source and Windows plugins with the user's supplied P-Slice files."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def verify(runtime):
    provenance = json.loads((ROOT/'vendor/p-slice/PROVENANCE.json').read_text())
    errors = []
    source_matches = runtime_matches = 0
    for record in provenance['files']:
        relative = Path(record['path'])
        if relative.is_absolute() or '..' in relative.parts:
            raise ValueError('Invalid plugin path in provenance')
        for kind, target in [('source', ROOT/'vendor/p-slice'/relative), ('runtime', runtime/relative)]:
            if not target.is_file():
                errors.append({'kind': kind, 'path': record['path'], 'reason': 'missing'})
            elif target.stat().st_size != record['bytes'] or hashlib.sha256(target.read_bytes()).hexdigest() != record['sha256']:
                errors.append({'kind': kind, 'path': record['path'], 'reason': 'changed'})
            elif kind == 'source':
                source_matches += 1
            else:
                runtime_matches += 1
    if (ROOT/'alsoft.txt').read_bytes() != (ROOT/'vendor/p-slice/plugins/alsoft.ini').read_bytes():
        errors.append({'kind': 'source', 'path': 'alsoft.txt', 'reason': 'config differs'})
    return {'source_archive': provenance['source'], 'archive_sha256': provenance['archive_sha256'],
            'files_supplied': len(provenance['files']), 'source_files_matched': source_matches,
            'runtime_files_matched': runtime_matches, 'all_match': not errors, 'errors': errors,
            'decoder_execution_tested': False}

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('runtime', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    result = verify(args.runtime.resolve())
    rendered = json.dumps(result, indent=2)+'\n'
    if args.output:
        args.output.write_text(rendered)
    print(rendered)
    raise SystemExit(0 if result['all_match'] else 1)

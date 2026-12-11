#!/usr/bin/env python3
"""Check reviewed resource staging and rejection of unreviewed changes."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile

import codename_resource_manifest as manifests
import stage_codename_resources as stager


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def must_reject(action, expected_message):
    try:
        action()
    except RuntimeError as error:
        if expected_message not in str(error):
            raise AssertionError('Unexpected rejection: ' + str(error)) from error
    else:
        raise AssertionError('Unreviewed change was accepted')


def main():
    actual_root = manifests.ROOT
    raw_manifest = actual_root / 'tools/codename-runtime-imports.json'
    upstream_bytes = raw_manifest.read_bytes()
    upstream = json.loads(upstream_bytes)
    current = manifests.load_manifest()
    layout = current['export_layout']
    expected_files = dict(upstream['files'])
    for original, target in layout.items():
        entry = expected_files.pop(original)
        if target is not None:
            expected_files[target] = entry
    if current['files'].keys() != expected_files.keys():
        raise AssertionError('Imported resource list changed')
    changed = {name for name, entry in current['files'].items()
               if entry['sha256'] != expected_files[name]['sha256']}
    if changed != set(manifests.LOCAL_RESOURCE_EDITS):
        raise AssertionError('Unexpected imported resource exceptions')
    cases = ['exact reviewed edits retain upstream provenance']
    previous_roots = manifests.ROOT, stager.ROOT
    try:
        with tempfile.TemporaryDirectory(prefix='serein-resource-staging-') as temporary:
            fixture = Path(temporary) / 'source'
            destination = Path(temporary) / 'package'
            fixture_manifest = fixture / 'tools/codename-runtime-imports.json'
            fixture_manifest.parent.mkdir(parents=True)
            records = {name: copy.deepcopy(upstream['files'][name]) for name in changed}
            for name in changed:
                target = fixture / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes((actual_root / name).read_bytes())
            control_name = 'assets/resource-guard-control.txt'
            control = fixture / control_name
            control.parent.mkdir(parents=True, exist_ok=True)
            control.write_bytes(b'unchanged upstream resource\n')
            records[control_name] = {'sha256': digest(control), 'bytes': control.stat().st_size}
            fixture_manifest.write_text(json.dumps({'files': records}))
            manifests.ROOT = stager.ROOT = fixture

            variant = copy.deepcopy(upstream)
            for original, target in layout.items():
                if target is not None:
                    variant['files'][original]['sha256'] = '0' * 64
                    must_reject(lambda: manifests.apply_export_layout(variant, actual_root), 'Unreviewed export omission')
                    cases.append('altered source provenance rejected for ' + original)
                    break
            stager.stage(destination)
            for name in records:
                if digest(destination / name) != digest(fixture / name):
                    raise AssertionError('Staged resource differs: ' + name)
            cases.append('reviewed edits and unchanged imports stage byte-identically')

            edited_name = sorted(changed)[0]
            edited = fixture / edited_name
            good = edited.read_bytes()
            edited.write_bytes(good + b' ')
            must_reject(lambda: stager.stage(destination), 'Reviewed local resource differs')
            edited.write_bytes(good)
            cases.append('unreviewed change to an edited shader is rejected')

            good = control.read_bytes()
            control.write_bytes(b'unreviewed replacement\n')
            must_reject(lambda: stager.stage(destination), 'Imported source differs')
            control.write_bytes(good)
            cases.append('unreviewed change to an ordinary imported resource is rejected')

            records[edited_name]['sha256'] = '0' * 64
            fixture_manifest.write_text(json.dumps({'files': records}))
            must_reject(lambda: stager.stage(destination), 'upstream provenance differs')
            cases.append('incorrect upstream provenance is rejected')
    finally:
        manifests.ROOT, stager.ROOT = previous_roots
    if raw_manifest.read_bytes() != upstream_bytes:
        raise AssertionError('Original import manifest was modified')
    print(json.dumps({'status': 'passed', 'checks': len(cases), 'cases': cases,
                      'imported_resources': len(current['files']),
                      'reviewed_local_edits': len(changed)}, indent=2))


if __name__ == '__main__':
    main()

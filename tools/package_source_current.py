#!/usr/bin/env python3
"""Package the complete verified source tree, assets, licenses and build tools.

No downloads, signing keys, compiler caches or compiled game outputs are added.
Run after both target builds and their verification have completed.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import zipfile

from record_build_inputs import ROOT, source_inputs

ROOT_EXCLUDED = {'.git', '.haxelib', '.toolchain', '.venv', 'export', 'dist'}
CACHE_NAMES = {'__pycache__', '.pytest_cache', '.gradle', '.cache', '.git', '.haxelib', '.toolchain', '.venv', 'node_modules'}
EXCLUDED_FILES = {
    'validation/.windows-native.lock',
    'vendor/p-slice/plugins/codec/.libavcodec_plugin.dll.FU9ZF4',
    'docs/img/.dialogue.gif.2t2kLs',
}
KEY_SUFFIXES = {'.keystore', '.jks', '.p12', '.pfx', '.key'}
MANIFEST_NAME = 'DELIVERY_MANIFEST.json'
RELOCATE_FROM = 'example_mods/README.txt'
RELOCATE_TO = 'example_mods/README-Optional-Mods.txt'
RELOCATE_SHA = 'a7dd4e9ad4a714ba21fa6f0fd89cfa638a367ce8ef88cc0f9a52580f08ad98de'
BLOCK = 4 * 1024 * 1024


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def stamp(path):
    value = path.stat()
    return (value.st_size, value.st_mtime_ns, value.st_ino)


def read_report(name):
    return json.loads((ROOT / name).read_text(encoding='utf-8'))


def portable_path(name):
    parts = PurePosixPath(name).parts
    if not parts or name.startswith('/') or any(part in ('', '.', '..') for part in parts):
        raise RuntimeError('Unsafe archive path: ' + name)
    for part in parts:
        if (part.endswith((' ', '.')) or any(ord(c) < 32 or c in '<>:"\\|?*' for c in part)
                or re.fullmatch(r'(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])', part.split('.')[0])):
            raise RuntimeError('Nonportable archive path: ' + name)


def entries():
    result = []
    for current, directories, files in os.walk(ROOT, followlinks=False):
        current = Path(current)
        relative_dir = current.relative_to(ROOT)
        allowed = []
        for name in sorted(directories):
            if name in CACHE_NAMES or (relative_dir == Path('.') and name in ROOT_EXCLUDED):
                continue
            path = current / name
            if path.is_symlink():
                raise RuntimeError('Unexpected source directory symlink: ' + str(path))
            allowed.append(name)
        directories[:] = allowed
        for filename in sorted(files):
            path = current / filename
            name = path.relative_to(ROOT).as_posix()
            if name == MANIFEST_NAME or name in EXCLUDED_FILES or path.suffix in {'.pyc', '.pyo'}:
                continue
            if path.is_symlink() or not stat.S_ISREG(path.stat().st_mode):
                raise RuntimeError('Unexpected nonregular source file: ' + name)
            if (path.suffix.lower() in KEY_SUFFIXES or filename in {'.env', 'credentials.json', 'id_rsa', 'id_ed25519'}):
                raise RuntimeError('Potential credential/signing file must be reviewed before packaging: ' + name)
            original = name
            if name == RELOCATE_FROM:
                if path.stat().st_size != 48 or sha(path) != RELOCATE_SHA:
                    raise RuntimeError('Optional-mods README differs from the reviewed document')
                name = RELOCATE_TO
            portable_path(name)
            result.append((path, original, name))
    result.sort(key=lambda entry: entry[2])
    folded = {}
    directories = set()
    for _, _, name in result:
        key = name.casefold()
        if key in folded:
            raise RuntimeError('Archive case collision: ' + folded[key] + ' / ' + name)
        folded[key] = name
        parts = PurePosixPath(name).parts
        directories.update('/'.join(parts[:i]).casefold() for i in range(1, len(parts)))
    if set(folded) & directories:
        raise RuntimeError('Archive has a file/directory collision')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    temporary = output.with_suffix(output.suffix + '.partial')
    if output.exists() or temporary.exists():
        raise RuntimeError('Refusing to overwrite an existing archive or partial archive')
    if ROOT in output.parents and output.relative_to(ROOT).parts[0] not in ROOT_EXCLUDED:
        raise RuntimeError('Output inside the source tree must be in dist/ or export/')
    before = source_inputs()
    frozen = read_report('validation/next-release/shared-freeze-inputs.json')
    android = read_report('validation/android-next-summary.json')
    windows = read_report('validation/windows-verification.json')
    native = read_report('validation/jslice-windows-success.json')
    if (before != frozen or android['status'] != 'passed' or windows['status'] != 'passed'
            or android['source']['sha256'] != before['sha256']
            or native['source_sha256'] != before['sha256']
            or native['native_compile_and_link'] != 'passed'):
        raise RuntimeError('The source tree or native verification is not the frozen successful build')
    selected = entries()
    inventory, stamps = {}, {}
    for path, original, name in selected:
        stamps[name] = stamp(path)
        inventory[name] = {'bytes': path.stat().st_size, 'sha256': sha(path)}
        if original != name:
            inventory[name]['original_source_path'] = original
    for name, expected in before['files'].items():
        if inventory.get(name, {}).get('sha256') != expected:
            raise RuntimeError('A compiled runtime input is missing or changed: ' + name)
    manifest = {
        'schema_version': 2,
        'release_date': '2026-11-07',
        'created_utc': datetime.now(timezone.utc).isoformat(),
        'application': android['application'],
        'actual_base': 'Recovered Serein 1.0.6; selected P-Slice 3.4.2 components',
        'requested_1_0_8_beta1_input_available': False,
        'compiled_runtime_source_sha256': before['sha256'],
        'compiled_runtime_input_count': len(before['files']),
        'android_apk': {k: android['artifact'][k] for k in ['bytes', 'sha256']},
        'windows_exe': {'bytes': native['bytes'], 'sha256': native['output_sha256']},
        'android_device_tested': False,
        'windows_execution_tested': False,
        'github_published': False,
        'packaging': {
            'complete_source_with_game_assets': True,
            'compiled_outputs_in_source_archive': False,
            'excluded_root_directories': sorted(ROOT_EXCLUDED),
            'excluded_cache_directories': sorted(CACHE_NAMES),
            'excluded_file_types': ['.pyc', '.pyo'],
            'excluded_generated_or_verified_incomplete_files': sorted(EXCLUDED_FILES),
            'signing_material_included': False,
            'documentation_only_relocation': {
                'from': RELOCATE_FROM, 'to': RELOCATE_TO, 'bytes': 48, 'sha256': RELOCATE_SHA,
                'reason': 'Preserve both differently cased README files on Windows',
                'compiled_runtime_inputs_changed': False,
                'note': 'A fresh build may use the new optional documentation filename; game data and code are byte-identical.'
            },
            'manifest_self_excluded_from_file_inventory': True,
            'casefold_conflicts': 0
        },
        'files': inventory
    }
    manifest_bytes = (json.dumps(manifest, ensure_ascii=False, indent=2) + '\n').encode('utf-8')
    (ROOT / MANIFEST_NAME).write_bytes(manifest_bytes)
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(temporary, 'x', zipfile.ZIP_DEFLATED, compresslevel=3, allowZip64=True) as archive:
        for path, _, name in selected:
            if stamp(path) != stamps[name]:
                raise RuntimeError('File changed before packing: ' + name)
            digest, length = hashlib.sha256(), 0
            info = zipfile.ZipInfo.from_file(path, name)
            info.compress_type = zipfile.ZIP_DEFLATED
            info._compresslevel = 3
            with path.open('rb') as source, archive.open(info, 'w') as target:
                for block in iter(lambda: source.read(BLOCK), b''):
                    target.write(block)
                    digest.update(block)
                    length += len(block)
            if (stamp(path) != stamps[name] or length != inventory[name]['bytes']
                    or digest.hexdigest() != inventory[name]['sha256']):
                raise RuntimeError('File changed while packing: ' + name)
        archive.writestr(MANIFEST_NAME, manifest_bytes)
    verified = 0
    with zipfile.ZipFile(temporary) as archive:
        if set(archive.namelist()) != set(inventory) | {MANIFEST_NAME} or len(archive.namelist()) != len(inventory) + 1:
            raise RuntimeError('ZIP inventory mismatch')
        if archive.read(MANIFEST_NAME) != manifest_bytes:
            raise RuntimeError('ZIP manifest mismatch')
        for name, record in inventory.items():
            with archive.open(name) as stream:
                digest = hashlib.file_digest(stream, 'sha256').hexdigest()
            if archive.getinfo(name).file_size != record['bytes'] or digest != record['sha256']:
                raise RuntimeError('Packaged source SHA256 mismatch: ' + name)
            verified += 1
    if source_inputs() != before:
        raise RuntimeError('Runtime inputs changed during source packaging')
    temporary.rename(output)
    report = {'status': 'passed', 'archive': str(output), 'bytes': output.stat().st_size,
              'sha256': sha(output), 'inventory_files_verified': verified,
              'archive_entries': verified + 1, 'zip_crc_and_every_file_sha256_verified': True,
              'compiled_runtime_inputs_verified': len(before['files']),
              'compiled_runtime_source_sha256': before['sha256'],
              'documentation_relocation': manifest['packaging']['documentation_only_relocation'],
              'casefold_conflicts': 0, 'source_changed_during_packaging': False}
    output.with_suffix('.verification.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(report, ensure_ascii=False, indent=2), flush=True)


if __name__ == '__main__':
    main()

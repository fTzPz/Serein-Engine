#!/usr/bin/env python3
"""Create the complete J-slice Windows + Android + source release after validation."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import shutil
import zipfile
from record_build_inputs import ROOT, source_inputs


def sha256(path):
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for block in iter(lambda: handle.read(4 * 1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path)
    parser.add_argument('--pc', type=Path, default=ROOT.parent / 'PC')
    parser.add_argument('--apk', type=Path, default=ROOT.parent / 'Android/JSliceEngine-v2.apk')
    args = parser.parse_args()
    destination = args.destination.resolve()
    destination.mkdir(parents=True, exist_ok=True)
    report = json.loads((ROOT / 'validation/jslice-verification.json').read_text())
    if report.get('status') != 'passed' or report.get('build_number') != 20003:
        raise RuntimeError('Validate build 20003 before packaging')
    if source_inputs()['sha256'] != report['source_sha256']:
        raise RuntimeError('Sources changed after validation')
    if sha256(args.pc / 'JSliceEngine.exe') != report['windows']['exe_sha256']:
        raise RuntimeError('Windows executable changed after validation')
    if sha256(args.apk) != report['android']['apk_sha256']:
        raise RuntimeError('APK changed after validation')
    excluded = {'.git', '.haxelib', 'export', '__pycache__'}
    entries = []
    for folder, prefix, skip in [(args.pc, 'PC', set()), (ROOT, 'Source', excluded)]:
        if not folder.is_dir():
            raise FileNotFoundError(folder)
        for path in sorted(folder.rglob('*')):
            relative = path.relative_to(folder)
            if not path.is_file() or any(part in skip for part in relative.parts):
                continue
            if prefix == 'Source' and relative.as_posix() == 'tools/save_source_checkpoint.py':
                continue
            if prefix == 'PC' and relative.as_posix() == 'PsychEngine.exe':
                continue
            if path.is_symlink():
                raise RuntimeError('Unexpected release symlink: ' + str(path))
            entries.append((path, prefix + '/' + relative.as_posix()))
    entries += [(args.apk, 'Android/JSliceEngine-v2.apk'), (ROOT / 'README_JSLICE_RU.md', 'README_RU.md')]
    names = [name for _, name in entries]
    if len(set(names)) != len(names):
        raise RuntimeError('Duplicate release paths')
    target = destination / 'J-slice-engine-v2.zip'
    temporary = destination / (target.name + '.partial')
    checksums = []
    with zipfile.ZipFile(temporary, 'w', zipfile.ZIP_DEFLATED, compresslevel=3, allowZip64=True) as package:
        for path, name in entries:
            checksums.append(sha256(path) + '  ' + name)
            compression = zipfile.ZIP_STORED if name.endswith('.apk') else zipfile.ZIP_DEFLATED
            package.write(path, name, compress_type=compression)
        package.writestr('SHA256SUMS.txt', '\n'.join(checksums) + '\n')
    with zipfile.ZipFile(temporary) as package:
        corrupt = package.testzip()
        if corrupt:
            raise RuntimeError('Corrupted archive entry: ' + corrupt)
        if len(package.namelist()) != len(set(package.namelist())):
            raise RuntimeError('Duplicate archive entries')
    temporary.replace(target)
    apk_copy = destination / 'JSliceEngine-v2.apk'
    if args.apk.resolve() != apk_copy:
        shutil.copyfile(args.apk, apk_copy)
    result = {'release': 'J-slice Engine v2', 'version': '2.0.1', 'build': 20003,
              'created_at': datetime.now(timezone.utc).isoformat(), 'source_sha256': report['source_sha256'],
              'archive': {'file': target.name, 'files': len(entries) + 1, 'bytes': target.stat().st_size,
                          'sha256': sha256(target), 'zip_crc_passed': True},
              'android_apk': {'file': apk_copy.name, 'bytes': apk_copy.stat().st_size, 'sha256': sha256(apk_copy)},
              'windows_exe_sha256': report['windows']['exe_sha256'],
              'physical_windows_execution_tested': False, 'physical_android_execution_tested': False}
    (destination / 'release.json').write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n')
    (destination / 'SHA256SUMS.txt').write_text(result['archive']['sha256'] + '  ' + target.name + '\n' +
                                            result['android_apk']['sha256'] + '  ' + apk_copy.name + '\n')
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()

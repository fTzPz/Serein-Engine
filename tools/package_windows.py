#!/usr/bin/env python3
"""Archive the verified Windows runtime and validate every ZIP entry."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import zipfile
from record_build_inputs import source_inputs
from windows_config import ROOT, app_config
from windows_paths import inspect as inspect_paths


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def package(folder, output):
    app = app_config()
    verification = json.loads((ROOT / 'validation/windows-verification.json').read_text())
    if verification['status'] != 'passed':
        raise RuntimeError('Windows package verification has not passed')
    source = verification['native_build']['source_sha256']
    if source_inputs()['sha256'] != source:
        raise RuntimeError('Source changed after Windows verification')
    for relative, expected in verification['modules_sha256'].items():
        if sha(folder / relative) != expected:
            raise RuntimeError('A native module changed after verification: ' + relative)
    notes = (app['title'] + '\nVersion ' + app['version'] + ', build ' + str(app['build_number']) + '\n\n'
             'Полностью распакуйте архив и запустите ' + app['file'] + '.exe.\n'
             'Сохраните assets/, mods/, plugins/, DLL и lime.ndll рядом с EXE.\n'
             'Сборка, линковка и статическая проверка пакета пройдены.\n'
             'Запуск и графика на Windows в этой среде не проверялись.\n')
    (folder / 'README-Windows.txt').write_text(notes, encoding='utf-8')
    (folder / 'BUILD-INFO.json').write_text(json.dumps(verification, indent=2) + '\n')
    paths, _ = inspect_paths(folder)
    if paths['file_collisions'] or paths['file_directory_conflicts']:
        raise RuntimeError('Windows paths conflict before ZIP creation: ' + json.dumps(paths))
    output.parent.mkdir(parents=True, exist_ok=True)
    uncompressed_size = sum(p.stat().st_size for p in folder.rglob('*') if p.is_file())
    if shutil.disk_usage(output.parent).free < uncompressed_size + 512 * 1024 * 1024:
        raise RuntimeError('Not enough free space for the standalone ZIP plus a 512 MiB reserve')
    temporary = output.with_suffix(output.suffix + '.partial')
    files = {}
    with zipfile.ZipFile(temporary, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=1, strict_timestamps=False) as archive:
        for path in sorted(folder.rglob('*')):
            if not path.is_file():
                continue
            relative = path.relative_to(folder).as_posix()
            data = path.read_bytes()
            name = app['file'] + '/' + relative
            archive.writestr(zipfile.ZipInfo.from_file(path, name, strict_timestamps=False), data,
                             compress_type=zipfile.ZIP_DEFLATED, compresslevel=1)
            files[name] = {'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
    with zipfile.ZipFile(temporary) as archive:
        names = archive.namelist()
        if len(names) != len(set(name.casefold() for name in names)):
            raise RuntimeError('ZIP contains casefold path collisions')
        if set(names) != set(files):
            raise RuntimeError('ZIP entry list differs from the staged package')
        for name, expected in files.items():
            data = archive.read(name)
            if len(data) != expected['bytes'] or hashlib.sha256(data).hexdigest() != expected['sha256']:
                raise RuntimeError('ZIP entry differs from the staged bytes: ' + name)
    temporary.replace(output)
    report = {'status': 'passed', 'archive': str(output), 'bytes': output.stat().st_size,
              'sha256': sha(output), 'files_verified': len(files), 'source_sha256': source,
              'exe_sha256': verification['exe_sha256'], 'windows_execution_tested': False,
              'casefold_conflicts': 0}
    (ROOT / 'validation/windows-package-files.json').write_text(json.dumps(files, indent=2) + '\n')
    (ROOT / 'validation/windows-package-zip.json').write_text(json.dumps(report, indent=2) + '\n')
    output.with_suffix(output.suffix + '.sha256').write_text(report['sha256'] + '  ' + output.name + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--folder', type=Path, default=ROOT / 'export/release/windows/bin')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    output = args.output or ROOT / ('dist/SereinEngine-Windows-build' + str(app_config()['build_number']) + '.zip')
    package(args.folder.resolve(), output.resolve())

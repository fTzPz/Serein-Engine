#!/usr/bin/env python3
"""Verify freshly linked Serein binaries and package Windows, APK and source."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET
import zipfile

from record_build_inputs import ROOT, source_inputs
from codename_resource_manifest import load_manifest
from verify_jslice_release import verify_android
from verify_windows_package import verify as verify_windows
from native_checks import lime_symbols


def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--pc', type=Path, default=ROOT.parent/'PC')
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--baseline-apk', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    project = ET.parse(ROOT/'Project.xml').getroot()
    app = project.find('app').attrib
    build = int(project.find('meta').attrib['build-number'])
    current = source_inputs()['sha256']
    records = {}
    outputs = {'windows': ROOT/'export/release/windows/obj/ApplicationMain.exe',
               'android-arm64': ROOT/'export/release/android/obj/libApplicationMain-64.so',
               'android-armv7': ROOT/'export/release/android/obj-v7/libApplicationMain-v7.so'}
    for target, output in outputs.items():
        record = json.loads((ROOT/'validation'/f'jslice-{target}-success.json').read_text())
        if (record.get('source_sha256') != current or record.get('native_compile_and_link') != 'passed'
                or record.get('version') != app['version'] or record.get('build') != build
                or record.get('output_sha256') != sha(output)):
            raise RuntimeError('Native build is stale or unverified: '+target)
        records[target] = record
    pc = args.pc.resolve()
    windows, passed = verify_windows(pc)
    if not passed:
        raise RuntimeError('Windows metadata or DLL verification failed: '+json.dumps(windows))
    if windows['exe_sha256'] != records['windows']['output_sha256']:
        raise RuntimeError('Packaged Windows EXE differs from freshly linked output')
    lime = Path((ROOT/'.haxelib/lime/.dev').read_text().strip())
    windows['lime_abi'] = lime_symbols(lime/'src/lime/_internal/backend/native/NativeCFFI.hx', pc/'lime.ndll', False)
    windows['icon_check'] = json.loads((ROOT/'validation/serein-windows-icon.json').read_text())
    context = json.loads((ROOT/'validation/serein-rebuild-context.json').read_text())
    windows['launch_attempt'] = context['windows_launch']
    saved_android = ROOT/'validation/serein-android-package.json'
    if saved_android.is_file() and args.baseline_apk is None:
        android=json.loads(saved_android.read_text())
        if android['apk_sha256'] != sha(args.apk):raise RuntimeError('APK changed after complete validation')
    else:
        android = verify_android(args.apk.resolve(), args.baseline_apk)
    for target, abi in [('android-arm64', 'arm64-v8a'), ('android-armv7', 'armeabi-v7a')]:
        if android['native_libraries'][abi]['libApplicationMain.so']['sha256'] != records[target]['output_sha256']:
            raise RuntimeError('APK does not contain the freshly linked library: '+abi)
    imported = load_manifest()
    platform_documents=[]
    with zipfile.ZipFile(args.apk) as apk:
        for name, entry in imported['files'].items():
            android_expected=entry['sha256']
            if name=='mods/readme.txt':
                # Project.xml packages the standard example_mods template on Android.
                # The imported Codename guide is used by the Windows staging route.
                android_expected=sha(ROOT/'example_mods/readme.txt')
                platform_documents.append({'path':name,'windows_source':'mods/readme.txt',
                                           'android_source':'example_mods/readme.txt',
                                           'windows_sha256':entry['sha256'],'android_sha256':android_expected})
            if sha(pc/name) != entry['sha256'] or hashlib.sha256(apk.read('assets/'+name)).hexdigest() != android_expected:
                raise RuntimeError('Codename resource differs between PC, APK and source: '+name)
        icons = [match[1] for line in android['badging']
                 if (match := re.fullmatch(r"application-icon-[0-9]+:'([^']+)'", line))]
        if any(name not in apk.namelist() for name in icons):raise RuntimeError('APK launcher resource path is missing')
        if len(icons) < 6:
            raise RuntimeError('APK launcher icons are missing: '+str(icons))
    tests = json.loads((ROOT/'validation/serein-rebuild-tests.json').read_text())
    if tests.get('source_sha256') != current or any(s.get('exit_code') != 0 for s in tests['suites']):
        raise RuntimeError('Current converter test results are missing or failed')
    report = {'release': app['title'], 'version': app['version'], 'build_number': build,
              'verified_at': datetime.now(timezone.utc).isoformat(),
              'status': 'native compilation and static artifact verification passed',
              'source_sha256': current, 'native_builds': records,
              'windows': windows, 'android': android, 'tests': tests,
              'codename_resources_verified_in_both_targets': len(imported['files']),
              'local_resource_edits': imported.get('local_resource_edits', {}),
              'platform_document_sources': platform_documents,
              'codename_restoration': imported.get('restoration'),
              'retained_existing_xml_fixes': imported.get('current_source_xml_fixes'),
              'launcher_icon_resources': icons,
              'gameplay_tested': False, 'android_device_tested': False}
    excluded = {'.git', '.haxelib', 'export', '__pycache__', '.gradle', 'validation'}
    entries = [(p, 'Windows/'+p.relative_to(pc).as_posix()) for p in sorted(pc.rglob('*')) if p.is_file()]
    entries += [(args.apk.resolve(), 'Android/SereinEngine-'+app['version']+'.apk')]
    entries += [(p, 'Source/'+p.relative_to(ROOT).as_posix()) for p in sorted(ROOT.rglob('*'))
                if p.is_file() and not any(part in excluded for part in p.relative_to(ROOT).parts)]
    if any(p.is_symlink() for p, _ in entries):
        raise RuntimeError('Unexpected release symlink')
    names = [name for _, name in entries]
    if len(names) != len(set(names)):
        raise RuntimeError('Duplicate package paths')
    checksums = [sha(p)+'  '+name for p, name in entries]
    source_checksums = [line for line in checksums if '  Source/' in line]
    report['packaged_source_tree_sha256'] = hashlib.sha256(('\n'.join(source_checksums)+'\n').encode()).hexdigest()
    readme = f'''Serein Engine {app['version']} — Windows x64 / Android ARM64 + ARMv7

Windows: распакуй всю папку Windows и запусти SereinEngine.exe.
Android: установи Android/SereinEngine-{app['version']}.apk (Android 6 и новее).

APK подписан ключом разработки. В Source/android-development.keystore
сохранён ключ для следующих сборок: alias androiddebugkey, пароль android.
Если старая установка подписана другим ключом, обновление поверх неё
невозможно. Перед её удалением сохрани моды и игровые сохранения.

В Source находятся код движка, ресурсы, встроенные скриптовые библиотеки,
точные версии внешних зависимостей и сценарии локальной сборки.
Компиляторы и загруженный кеш .haxelib в архив не включены.
Подробности: Source/REBUILD_SEREIN_2026-11-02_RU.md.

Обе версии скомпилированы локально без GitHub Actions. Проверены сведения
о версиях, DLL и нативные функции, APK-подпись, обе Android ABI, выравнивание
ARM64 на 16 КБ, иконки и CRC архива. Отчёт — Verification.json.
SHA-256 отдельных файлов — SHA256SUMS.txt.

Игровой запуск на Windows-ПК и Android-устройстве и прохождение сторонних
модов этими проверками не подтверждены. Попытка запуска EXE через Wine
остановилась на ограничении среды: wineserver socket Operation not permitted.
'''

    args.output.parent.mkdir(parents=True, exist_ok=True)
    temporary = args.output.with_suffix('.zip.partial')
    with zipfile.ZipFile(temporary, 'w', zipfile.ZIP_DEFLATED, compresslevel=3, allowZip64=True) as out:
        for path, name in entries:
            out.write(path, name, compress_type=zipfile.ZIP_STORED if name.endswith('.apk') else zipfile.ZIP_DEFLATED)
        out.writestr('Verification.json', json.dumps(report, ensure_ascii=False, indent=2)+'\n')
        out.writestr('README.txt', readme)
        out.writestr('SHA256SUMS.txt', '\n'.join(checksums)+'\n')
    with zipfile.ZipFile(temporary) as package:
        bad = package.testzip()
        if bad:
            raise RuntimeError('Corrupt ZIP entry: '+bad)
    temporary.replace(args.output)
    summary = {'archive': args.output.name, 'bytes': args.output.stat().st_size, 'sha256': sha(args.output),
               'windows_exe_sha256': windows['exe_sha256'], 'android_apk_sha256': android['apk_sha256'],
               'zip_crc_passed': True, 'gameplay_tested': False, 'android_device_tested': False}
    (ROOT/'validation/serein-release-verification.json').write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    args.output.with_suffix('.json').write_text(json.dumps(summary, indent=2)+'\n')
    print(json.dumps(summary, indent=2), flush=True)


if __name__ == '__main__':
    main()

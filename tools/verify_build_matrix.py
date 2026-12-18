#!/usr/bin/env python3
"""Check all deliverables against their signed or linked bytes and a common source fingerprint."""
from pathlib import Path
import argparse
import hashlib
import json
import zipfile
from android_config import ROOT, ABI_TARGETS, app_config
from build_apk_variants import validate
from record_build_inputs import source_inputs

REPORTS = ROOT / 'validation'


def read(name):
    return json.loads((REPORTS / name).read_text())


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def verify(windows, android, variant):
    app = app_config()
    source = source_inputs()['sha256']
    targets = {}
    for target in ['windows', *ABI_TARGETS.values()]:
        proof = read('jslice-' + target + '-success.json')
        require(proof['target'] == target and proof['native_compile_and_link'] == 'passed', target)
        require(proof['version'] == app['version'] and proof['build'] == app['build_number'], 'Version mismatch')
        require(proof['source_sha256'] == source == read('jslice-build-inputs-' + target + '.json')['sha256'],
                'Source mismatch on ' + target)
        targets[target] = proof
    pc = read('windows-package-zip.json')
    pe = read('windows-verification.json')
    require(pc['status'] == pe['status'] == 'passed', 'Windows verification failed')
    require(pe['current_source_matches_build'] and pe['executable_matches_native_link'], 'Stale PE')
    require(pc['source_sha256'] == source and pc['sha256'] == digest(windows), 'Windows ZIP changed')
    with zipfile.ZipFile(windows) as package:
        members = [n for n in package.namelist() if Path(n).name == app['file'] + '.exe']
        require(len(members) == 1, 'Expected one Windows executable')
        with package.open(members[0]) as stream:
            binary = hashlib.file_digest(stream, 'sha256').hexdigest()
    require(binary == pc['exe_sha256'] == targets['windows']['output_sha256'], 'Wrong executable')
    reports = {abi: read('verified-' + abi + '-' + variant + '.json') for abi in ('Universal', *ABI_TARGETS)}
    mobile = validate(reports, source)
    for name, sha in mobile['apks'].items():
        require(Path(name).name == name and digest(android/name) == sha, 'APK mismatch: ' + name)
    for abi, target in ABI_TARGETS.items():
        native = mobile['native_libraries'][abi]['libApplicationMain.so']
        require(native == targets[target]['output_sha256'], 'Native byte mismatch for ' + abi)
    for report in reports.values():
        require(report['application'] == app, 'Wrong Android application')
        require(report['apk']['alignment_passed'] and report['apk']['zip_crc_passed'], 'APK verification failed')
        require(report['packaged_assets']['status'] == 'passed', 'APK asset verification failed')
    return {
        'application': app, 'status': 'passed', 'source_sha256': source,
        'native_builds': targets, 'windows': {**pc, 'archive': windows.name}, 'android': mobile,
        'package_checks': {name: {
            'verified_assets': r['packaged_assets']['verified_entries'],
            'dex_classes': r['apk']['dex_defined_classes'],
            'bytes': r['apk']['bytes'], 'alignment_passed': r['apk']['alignment_passed'],
            'abis': sorted(r['apk']['native_libraries'])
        } for name, r in reports.items()},
        'device_execution': {'Windows': False, 'Android': False}
    }


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--windows-zip', type=Path, required=True)
    cli.add_argument('--apk-dir', type=Path, required=True)
    cli.add_argument('--variant', choices=['debug', 'release'], default='debug')
    cli.add_argument('--output', type=Path, default=REPORTS / 'build-matrix.json')
    args = cli.parse_args()
    args.output.unlink(missing_ok=True)
    result = verify(args.windows_zip, args.apk_dir, args.variant)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print('PASS: Windows x64, Android Universal, arm64-v8a and armeabi-v7a', result['source_sha256'])

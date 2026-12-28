#!/usr/bin/env python3
"""Package one verified native build as three independently signed and checked APKs."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
from android_config import ROOT, ABI_TARGETS, app_config
from record_build_inputs import source_inputs

REPORTS = ROOT / 'validation'


def run(script, *args):
    subprocess.run([sys.executable, str(ROOT / 'tools' / script), *map(str, args)], cwd=ROOT, check=True)


def validate(reports, expected_source):
    certificates = set()
    hashes = {}
    paths, apk_digests = set(), set()
    if set(reports) != {'Universal', *ABI_TARGETS}:
        raise ValueError('All three APK reports are required')
    for name, report in reports.items():
        if report['status'] != 'passed' or report['source_sha256'] != expected_source:
            raise ValueError('Incorrect or stale report for ' + name)
        apk = report['apk']
        filename, digest = apk['apk'], apk['apk_sha256']
        if not filename or not digest:
            raise ValueError('Missing APK identity for ' + name)
        path = str(Path(filename).resolve())
        if path in paths or digest in apk_digests:
            raise ValueError('APK reused for multiple variants: ' + name)
        paths.add(path)
        apk_digests.add(digest)
        certificates.add(apk['certificate_sha256'])
        expected = set(ABI_TARGETS) if name == 'Universal' else {name}
        if set(apk['native_libraries']) != expected:
            raise ValueError('Incorrect ABI set for ' + name)
        for abi, libraries in apk['native_libraries'].items():
            actual = {library: data['sha256'] for library, data in libraries.items()}
            if not actual or not all(actual.values()):
                raise ValueError('Missing native library digests for ' + abi)
            if hashes.setdefault(abi, actual) != actual:
                raise ValueError('Different native libraries in APKs for ' + abi)
    if len(certificates) != 1 or not all(certificates):
        raise ValueError('All APKs must have the same signing certificate')
    return {'source_sha256': expected_source, 'signer_sha256': certificates.pop(),
            'native_libraries': hashes, 'status': 'passed',
            'apks': {r['apk']['apk']: r['apk']['apk_sha256'] for r in reports.values()}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--variant', default='debug', choices=['debug', 'release'])
    parser.add_argument('--output-dir', type=Path, default=ROOT / 'dist')
    parser.add_argument('--resume', action='store_true', help='Verify any existing APK before reusing it')
    args = parser.parse_args()
    version = app_config()['build_number']
    dest = args.output_dir.resolve()
    dest.mkdir(exist_ok=True, parents=True)
    summary = REPORTS / ('apk-variants-' + args.variant + '.json')
    summary.unlink(missing_ok=True)
    current = source_inputs()['sha256']
    for target in ABI_TARGETS.values():
        native = json.loads((REPORTS / ('jslice-' + target + '-success.json')).read_text())
        if native['native_compile_and_link'] != 'passed' or native['source_sha256'] != current:
            raise RuntimeError('Recompile ' + target + ' from the current source')
    run('stage_android_libraries.py')
    proofs = {}
    for abi in ('Universal', *ABI_TARGETS):
        flags = [] if abi == 'Universal' else ['--abi', abi]
        apk = dest / f'SereinEngine-{version}-{abi}-{args.variant.title()}.apk'
        report = REPORTS / f'verified-{abi}-{args.variant}.json'
        if not (args.resume and apk.is_file()):
            run('assemble_android.py', '--variant', args.variant, '--output', apk, *flags)
        run('verify_android.py', apk, '--report', report, *flags)
        proofs[abi] = json.loads(report.read_text())
        with apk.open('rb') as stream:
            if hashlib.file_digest(stream, 'sha256').hexdigest() != proofs[abi]['apk']['apk_sha256']:
                raise RuntimeError('APK changed during verification')
    if source_inputs()['sha256'] != current:
        raise RuntimeError('Sources changed during packaging')
    result = validate(proofs, current)
    summary.write_text(json.dumps(result, indent=2) + '\n')
    print('All three APKs verified:', summary)


if __name__ == '__main__':
    main()

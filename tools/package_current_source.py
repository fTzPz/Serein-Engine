#!/usr/bin/env python3
"""Package complete source only after the three native builds match one freeze.

The public source archive excludes compiler caches, compiled outputs and private
signing material. Its inventory covers every included file except the inventory
itself. This tool does not execute the game or claim device/GPU validation.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import zipfile

from android_config import app_config
from record_build_inputs import ROOT, source_inputs

EXCLUDED_DIRECTORIES = {
    '.git', '.haxelib', '.toolchain', '.venv', '.gradle', '.cache',
    '.pytest_cache', '__pycache__', 'node_modules',
}
EXCLUDED_ROOT_DIRECTORIES = {'dist', 'export'}
EXCLUDED_SUFFIXES = {'.pyc', '.pyo', '.keystore', '.jks', '.p12', '.pfx', '.pem', '.key', '.lock'}
OUTPUTS = {
    'windows': 'export/release/windows/obj/ApplicationMain.exe',
    'android-arm64': 'export/release/android/obj/libApplicationMain-64.so',
    'android-armv7': 'export/release/android/obj-v7/libApplicationMain-v7.so',
}
# These exact media-copy fragments were inherited from the recovered build20004
# archive or the build20007 source snapshot. Their bytes are part of the frozen
# native inputs. Retain those bytes so the source archive reproduces the inputs;
# other transfer remnants are rejected. The three additional build20007 entries
# were checked against the original snapshot and are exact prefixes of their
# adjacent complete media files. No runtime fingerprint or native evidence is
# rewritten; see validation/build20007/retained-media-fragments.json.
FROZEN_LEGACY_FILES = {
    'assets/videos/commercials/.boyfriend everywhere.mp4.vWxEYR.5kUkuP': {
        'bytes': 6815744,
        'sha256': 'fd9d077b66f4743ba1f055c04d4934bf2f6842d970503d9eb19afc45708ba5ee',
    },
    'assets/videos/commercials/.boyfriend everywhere.mp4.vWxEYR': {
        'bytes': 10223616,
        'sha256': '537abca2c12e4910b2455f6a3f9264c726b22e2cf7ea3e9ac8fd5a5374868658',
    },
    'assets/shared/music/.offsetSong.ogg.H7DDbw': {
        'bytes': 1048576,
        'sha256': '9eca0bee2c201bbdc4f41308e9033334fac60a429167f95836ab1ce18f90305c',
    },
    'assets/songs/pico/song/.Inst.ogg.UdIQxI': {
        'bytes': 1048576,
        'sha256': '62d9116aada6f08e0559e9df94b08f799537e411cc3de7afb8e9b38c8841085b',
    },
    'assets/videos/commercials/.toyCommercial.mp4.Km0Bh7': {
        'bytes': 14942208,
        'sha256': '7f82aa8817f30d5b99a18dde9d00173c612ba08f5850b4d2b7abffec9c80a38f',
    },
}


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def read_json(path):
    return json.loads(path.read_text(encoding='utf-8'))


def native_evidence(current, application):
    builds = {}
    for target, relative in OUTPUTS.items():
        proof = read_json(ROOT / 'validation' / ('jslice-' + target + '-success.json'))
        inputs = read_json(ROOT / 'validation' / ('jslice-build-inputs-' + target + '.json'))
        binary = ROOT / relative
        if (proof.get('target') != target or proof.get('source_sha256') != current
                or inputs.get('sha256') != current
                or proof.get('native_compile_and_link') != 'passed'
                or proof.get('version') != application['version']
                or proof.get('build') != application['build_number']
                or not binary.is_file() or proof.get('bytes') != binary.stat().st_size
                or proof.get('output_sha256') != digest(binary)):
            raise RuntimeError('Missing, stale or mismatching native evidence: ' + target)
        builds[target] = proof
    return builds


def inventory():
    files = {}
    for directory, subdirectories, names in os.walk(ROOT, followlinks=False):
        folder = Path(directory)
        retained = []
        for name in sorted(subdirectories):
            if name in EXCLUDED_DIRECTORIES or (folder == ROOT and name in EXCLUDED_ROOT_DIRECTORIES):
                continue
            child = folder / name
            if child.is_symlink():
                raise RuntimeError('Unexpected source directory symlink: ' + str(child))
            retained.append(name)
        subdirectories[:] = retained
        for name in sorted(names):
            path = folder / name
            relative = path.relative_to(ROOT).as_posix()
            if relative == 'DELIVERY_MANIFEST.json' or path.suffix.lower() in EXCLUDED_SUFFIXES:
                continue
            if name.endswith(('.partial', '.tmp')) or re.fullmatch(r'\..+\.[A-Za-z0-9]{6}', name):
                legacy = FROZEN_LEGACY_FILES.get(relative)
                if not legacy or path.stat().st_size != legacy['bytes'] or digest(path) != legacy['sha256']:
                    raise RuntimeError('Unexpected transient file in source; inspect it before packaging: ' + relative)
            if path.is_symlink() or not path.is_file():
                raise RuntimeError('Source inventory requires ordinary files: ' + relative)
            files[relative] = {'bytes': path.stat().st_size, 'sha256': digest(path)}
    folded = {}
    for name in files:
        key = name.casefold()
        if key in folded:
            raise RuntimeError('Case-insensitive source path collision: ' + folded[key] + ', ' + name)
        folded[key] = name
    return dict(sorted(files.items()))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--windows-zip', type=Path, required=True)
    parser.add_argument('--tests', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--feature', default='Serein Engine native build',
                        help='Feature description for this verified release')
    parser.add_argument('--base-description',
                        default='Recovered Serein 1.0.6 with previously integrated P-Slice components')
    args = parser.parse_args()
    output = args.output.resolve()
    if output.is_relative_to(ROOT):
        raise RuntimeError('Keep the delivery archive outside its source tree')
    if output.exists():
        raise RuntimeError('Refusing to replace an existing source archive: ' + str(output))

    application = app_config()
    runtime = source_inputs()
    current = runtime['sha256']
    builds = native_evidence(current, application)
    tests = read_json(args.tests)
    if (tests.get('status') != 'passed' or tests.get('source_sha256') != current
            or not tests.get('suites') or any(item.get('exit_code') != 0 for item in tests['suites'])):
        raise RuntimeError('Current regression evidence is missing or failed')
    for item in tests['suites']:
        log = ROOT / item['log']
        if not log.is_file() or digest(log) != item['log_sha256']:
            raise RuntimeError('Regression log changed: ' + item['suite'])

    gles_path = ROOT / 'validation/graphics-build20006/gles-driver-validation.json'
    gles = read_json(gles_path)
    if gles.get('passed') is not True or not gles.get('cases') or not all(case.get('passed') for case in gles['cases']):
        raise RuntimeError('Current software GLES shader validation did not pass')
    for relative, expected in gles['production_sha256'].items():
        if digest(ROOT / 'source' / relative) != expected:
            raise RuntimeError('Software GLES validation is stale: ' + relative)

    windows = read_json(ROOT / 'validation/windows-package-zip.json')
    android = read_json(ROOT / 'validation/android-verification.json')
    for label, result in [('Windows', windows), ('Android', android)]:
        if result.get('status') != 'passed' or result.get('source_sha256') != current:
            raise RuntimeError(label + ' artifact verification is not current')
    if (digest(args.windows_zip) != windows['sha256']
            or args.windows_zip.stat().st_size != windows['bytes']
            or windows['exe_sha256'] != builds['windows']['output_sha256']):
        raise RuntimeError('Windows ZIP differs from its verified package')
    if digest(args.apk) != android['apk']['apk_sha256'] or args.apk.stat().st_size != android['apk']['bytes']:
        raise RuntimeError('APK differs from its verified package')
    for target, abi in [('android-arm64', 'arm64-v8a'), ('android-armv7', 'armeabi-v7a')]:
        if android['apk']['native_libraries'][abi]['libApplicationMain.so']['sha256'] != builds[target]['output_sha256']:
            raise RuntimeError('APK native library provenance differs: ' + abi)

    old_manifest = ROOT / 'DELIVERY_MANIFEST.json'
    previous = {}
    previous = {}
    if old_manifest.exists():
        previous = read_json(old_manifest)
        previous_build = previous.get('application', {}).get('build_number')
        if previous_build is not None and previous_build != application['build_number']:
            historical = ROOT / 'validation' / ('baseline-build' + str(previous_build)) / 'source-delivery-manifest.json'
            historical.parent.mkdir(parents=True, exist_ok=True)
            if historical.exists() and historical.read_bytes() != old_manifest.read_bytes():
                raise RuntimeError('Historical source manifest already differs')
            if not historical.exists():
                historical.write_bytes(old_manifest.read_bytes())

    files = inventory()
    for name, expected in runtime['files'].items():
        if name not in files or files[name]['sha256'] != expected:
            raise RuntimeError('Compiled runtime input is missing or changed in source inventory: ' + name)
    previous_application = previous.get('application', {})
    baseline_certificate = previous.get('android_signing', {}).get('certificate_sha256')
    baseline_build = previous_application.get('build_number')
    certificate = android['apk']['certificate_sha256']
    baseline_matches = (certificate == baseline_certificate) if baseline_certificate else None
    previous_package = previous_application.get('packageName', previous_application.get('package'))
    current_package = application.get('packageName', application.get('package'))
    update_supported = (baseline_matches and previous_package == current_package
                        and isinstance(baseline_build, int)
                        and application['build_number'] > baseline_build) if baseline_certificate else None
    manifest = {
        'schema_version': 3,
        'created_utc': datetime.now(timezone.utc).isoformat(),
        'application': application,
        'feature': args.feature,
        'actual_base': args.base_description,
        'requested_1_0_8_beta1_input_available': False,
        'compiled_runtime_source_sha256': current,
        'compiled_runtime_input_count': len(runtime['files']),
        'native_builds': builds,
        'android_apk': {'name': args.apk.name, 'bytes': args.apk.stat().st_size, 'sha256': digest(args.apk)},
        'windows_zip': {'name': args.windows_zip.name, 'bytes': args.windows_zip.stat().st_size,
                        'sha256': digest(args.windows_zip)},
        'android_signing': {
            'kind': 'development/debug', 'certificate_sha256': certificate,
            'baseline_build_number': baseline_build,
            'baseline_certificate_sha256': baseline_certificate,
            'baseline_certificate_matches': baseline_matches,
            'same_package_update_supported': update_supported,
            'private_key_in_public_source': False,
        },
        'tests': tests,
        'android_device_tested': False,
        'windows_execution_tested': False,
        'gpu_rendering_tested': False,
        'gpu_validation_scope': 'No complete native game frame or physical GPU; software EGL shader fixtures are recorded separately.',
        'software_gles2_shader_validation': {
            'passed': True, 'scope': gles['scope'],
            'report': gles_path.relative_to(ROOT).as_posix(),
            'report_sha256': digest(gles_path),
            'checks': len(gles['cases']),
            'render_readpixels_cases': sum(case.get('expectation') == 'render' for case in gles['cases']),
            'expected_rejection_cases': sum(case.get('expectation') != 'render' for case in gles['cases']),
            'physical_android_device_tested': False,
        },
        'github_published': False,
        'packaging': {
            'complete_source_with_game_assets': True,
            'compiled_outputs_in_source_archive': False,
            'excluded_cache_directories': sorted(EXCLUDED_DIRECTORIES),
            'excluded_root_output_directories': sorted(EXCLUDED_ROOT_DIRECTORIES),
            'excluded_private_or_temporary_suffixes': sorted(EXCLUDED_SUFFIXES),
            'exact_legacy_assets_retained_from_frozen_inputs': FROZEN_LEGACY_FILES,
        },
        'files': files,
    }
    old_manifest.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = output.with_suffix(output.suffix + '.partial')
    if temporary.exists():
        raise RuntimeError('Inspect existing partial archive before retrying: ' + str(temporary))
    archived = {**files, 'DELIVERY_MANIFEST.json': {
        'bytes': old_manifest.stat().st_size, 'sha256': digest(old_manifest)}}
    with zipfile.ZipFile(temporary, 'w', zipfile.ZIP_DEFLATED, compresslevel=2, strict_timestamps=False) as archive:
        for name in sorted(archived):
            archive.write(ROOT / name, name)
    with zipfile.ZipFile(temporary) as archive:
        if len(archive.infolist()) != len(archived) or set(archive.namelist()) != set(archived):
            raise RuntimeError('Source ZIP inventory differs')
        for name, expected in archived.items():
            info = archive.getinfo(name)
            with archive.open(info) as stream:
                actual = hashlib.file_digest(stream, 'sha256').hexdigest()
            if info.file_size != expected['bytes'] or actual != expected['sha256']:
                raise RuntimeError('Source ZIP entry differs: ' + name)
    if source_inputs()['sha256'] != current:
        raise RuntimeError('Runtime inputs changed while packaging source')
    # The output was checked above, and publication never replaces another file.
    os.link(temporary, output)
    temporary.unlink()
    result = {'status': 'passed', 'archive': output.name, 'bytes': output.stat().st_size,
              'sha256': digest(output), 'source_sha256': current,
              'inventory_files_sha256_verified': len(files), 'archive_entries_verified': len(archived),
              'casefold_conflicts': 0, 'runtime_inputs_verified': len(runtime['files'])}
    output.with_suffix('.packaging.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()

#!/usr/bin/env python3
"""Verify a Serein APK against current sources and the selected native ABIs."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import zipfile
from android_config import ROOT, app_config, android_config
from codename_resource_manifest import load_manifest
from record_build_inputs import source_inputs
from verify_jslice_release import verify_android


def file_digest(handle):
    digest = hashlib.sha256()
    for block in iter(lambda: handle.read(4 * 1024 * 1024), b''):
        digest.update(block)
    return digest.hexdigest()


def verify_packaged_assets(apk):
    manifest = json.loads((ROOT/'validation/current-assets-android.json').read_text())
    imports = load_manifest()
    if manifest.get('status') != 'passed' or manifest.get('platform') != 'android':
        raise RuntimeError('Current Android asset staging manifest is missing or failed')
    expected = {}

    def add(relative, source, digest):
        original = (ROOT/source).resolve()
        if not original.is_relative_to(ROOT) or not original.is_file():
            raise RuntimeError('Missing or invalid asset source: '+source)
        with original.open('rb') as handle:
            if file_digest(handle) != digest:
                raise RuntimeError('Asset manifest does not match current source: '+source)
        if relative in expected and expected[relative]['sha256'] != digest:
            raise RuntimeError('Conflicting asset manifests: '+relative)
        expected[relative] = {'sha256':digest, 'bytes':original.stat().st_size}

    for relative, entry in manifest['files'].items():
        add(relative, entry['source'], entry['sha256'])
    for relative, entry in imports['files'].items():
        add(relative, relative, entry['sha256'])
    for source in (ROOT/'licenses').rglob('*'):
        if source.is_file():
            with source.open('rb') as handle:
                digest = file_digest(handle)
            relative = source.relative_to(ROOT).as_posix()
            add(relative, relative, digest)
    # AAPT omits non-game directory placeholders and dot-prefixed media-copy
    # fragments retained in the frozen source snapshot. Only the exact records
    # below are exempt; every complete media asset is still required and hashed.
    allowed_metadata = {'assets/embed/.gitkeep', 'assets/shared/.gitkeep'}
    metadata_sha256 = '71d902cf153fad43bcbf8e77bbfb232b1ebec95551a117539e1a473a99b1ff10'
    allowed_media_fragments = {
        'assets/shared/music/.offsetSong.ogg.H7DDbw': {
            'bytes': 1048576,
            'sha256': '9eca0bee2c201bbdc4f41308e9033334fac60a429167f95836ab1ce18f90305c',
            'complete_asset': 'assets/shared/music/offsetSong.ogg',
        },
        'assets/songs/pico/song/.Inst.ogg.UdIQxI': {
            'bytes': 1048576,
            'sha256': '62d9116aada6f08e0559e9df94b08f799537e411cc3de7afb8e9b38c8841085b',
            'complete_asset': 'assets/songs/pico/song/Inst.ogg',
        },
    }
    excluded = []
    with zipfile.ZipFile(apk) as package:
        names = set(package.namelist())
        for relative, entry in expected.items():
            name = 'assets/'+relative
            if name not in names:
                if relative in allowed_metadata and entry['bytes'] == 102 and entry['sha256'] == metadata_sha256:
                    excluded.append({'path':relative, 'bytes':102, 'sha256':metadata_sha256,
                        'kind':'Original directory-placeholder comment, not a game resource',
                        'reason':'Version-control metadata omitted by AAPT'})
                    continue
                fragment = allowed_media_fragments.get(relative)
                if fragment and all(entry[key] == fragment[key] for key in ('bytes', 'sha256')):
                    complete = fragment['complete_asset']
                    if (complete not in expected or 'assets/'+complete not in names
                            or expected[complete]['bytes'] <= fragment['bytes']):
                        raise RuntimeError('Complete media for retained source fragment is missing: '+relative)
                    with (ROOT/complete).open('rb') as handle:
                        prefix_sha256 = hashlib.sha256(handle.read(fragment['bytes'])).hexdigest()
                    if prefix_sha256 != fragment['sha256']:
                        raise RuntimeError('Retained source fragment differs from complete media: '+relative)
                    excluded.append({'path':relative, **fragment,
                        'complete_asset_sha256':expected[complete]['sha256'],
                        'kind':'Frozen source media-copy fragment; exact prefix of the complete asset',
                        'reason':'AAPT omits dot-prefixed copy fragments; the complete media asset is verified separately'})
                    continue
                raise RuntimeError('Missing packaged asset: '+relative)
            with package.open(name) as handle:
                if file_digest(handle) != entry['sha256']:
                    raise RuntimeError('Packaged asset differs from current source: '+relative)
    return {'status':'passed', 'verified_entries':len(expected)-len(excluded),
        'current_manifest_entries':len(manifest['files']), 'import_manifest_entries':len(imports['files']),
        'local_resource_edits':imports.get('local_resource_edits', {}),
        'excluded_non_game_metadata':excluded, 'project_licenses_verified':True,
        'scope':'SHA256 comparison of current source, staged manifests and signed APK assets'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk', type=Path)
    parser.add_argument('--report', type=Path, default=ROOT/'validation/android-verification.json')
    from android_config import ABI_TARGETS, add_abi, selected_abis
    add_abi(parser)
    args = parser.parse_args()
    args.report.unlink(missing_ok=True)
    current = source_inputs()['sha256']
    builds = {}
    targets = {ABI_TARGETS[abi]:abi for abi in selected_abis(args.abi)}
    for target in targets:
        result = json.loads((ROOT/'validation'/('jslice-'+target+'-success.json')).read_text())
        if result.get('native_compile_and_link') != 'passed' or result.get('source_sha256') != current:
            raise RuntimeError('Native output was not compiled from the current source: '+target)
        builds[target] = result
    apk = verify_android(args.apk.resolve(), single_abi=args.abi)
    for target, abi in targets.items():
        if builds[target]['output_sha256'] != apk['native_libraries'][abi]['libApplicationMain.so']['sha256']:
            raise RuntimeError('Packaged ABI does not match successful native build: '+target)
    assets = verify_packaged_assets(args.apk.resolve())
    report = {'status':'passed', 'verified_at':datetime.now(timezone.utc).isoformat(),
        'application':app_config(), 'toolchain':android_config(), 'source_sha256':current,
        'native_builds':builds, 'apk':apk, 'packaged_assets':assets, 'physical_device_tested':False,
        'verification_scope':'Source/build provenance, package contents, signing, native symbols and 16 KB alignment; no gameplay/GPU/device validation.'}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2)+'\n')
    print(json.dumps({'status':'passed','apk':str(args.apk),'sha256':apk['apk_sha256'],
        'physical_device_tested':False,'report':str(args.report)},indent=2))


if __name__ == '__main__':
    main()

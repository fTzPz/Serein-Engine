#!/usr/bin/env python3
"""Verify the current Windows/Android release without executing either game."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import xml.etree.ElementTree as ET
import zipfile
from record_build_inputs import ROOT, source_inputs
from native_checks import elf_info,lime_symbols,dex_classes
from android_config import app_config

def sha256(path):
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for block in iter(lambda: handle.read(4 * 1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()

def command(*args):
    return subprocess.run([str(a) for a in args], check=True, text=True,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout

def verify_android(apk, baseline=None, single_abi=None):
    from android_config import selected_abis
    expected_abis=set(selected_abis(single_abi))
    build = Path(os.environ['ANDROID_SDK_ROOT']) / 'build-tools/36.0.0'
    java = Path(os.environ['JAVA_HOME']) / 'bin/java'
    metadata = command(build / 'aapt2', 'dump', 'badging', apk)
    project=ET.parse(ROOT/'Project.xml').getroot()
    app=app_config();meta=project.find('meta')
    expected = [f"name='{app['packageName']}'", f"versionCode='{meta.attrib['build-number']}'",
                f"versionName='{app['version']}'", f"application-label:'{app['title']}'"]
    if not all(item in metadata for item in expected):
        raise RuntimeError('Unexpected Android application metadata: ' + metadata[:1200])
    signature = command(java, '-jar', build / 'lib/apksigner.jar', 'verify', '--verbose', '--print-certs', apk)
    pattern = r'Signer #1 certificate SHA-256 digest: ([0-9a-fA-F]+)'
    current_cert = re.search(pattern, signature)
    if not current_cert:raise RuntimeError('APK signer certificate is missing')
    baseline_matches=None
    if baseline is not None:
        baseline_signature = command(java, '-jar', build / 'lib/apksigner.jar', 'verify', '--print-certs', baseline)
        old_cert = re.search(pattern, baseline_signature)
        baseline_matches=bool(old_cert and current_cert[1].lower() == old_cert[1].lower())
        if not baseline_matches:raise RuntimeError('APK certificate differs from the previous project APK')
    alignment = command(build / 'zipalign', '-c', '-P', '16', '4', apk)
    libraries = {}
    with zipfile.ZipFile(apk) as package:
        names = package.namelist()
        if len(names) != len(set(names)):
            raise RuntimeError('Duplicate APK entries')
        corrupt = package.testzip()
        if corrupt:
            raise RuntimeError('Corrupted APK entry: ' + corrupt)
        if not {'AndroidManifest.xml', 'classes.dex', 'resources.arsc'} <= set(names):
            raise RuntimeError('Incomplete APK')
        definitions=set()
        for name in names:
            if re.fullmatch(r'classes(?:[0-9]+)?\.dex',name):definitions.update(dex_classes(package.read(name)))
        required_classes={
            'Lorg/serein/engine/MainActivity;',
            'Lorg/serein/engine/MobileBridge;',
            'Lorg/serein/engine/ModArchive;',
            'Lorg/serein/engine/ModImportActivity;',
            'Lorg/serein/engine/SafeAreaBridge;',
            'Lorg/serein/engine/StorageMigration;',
            'Lorg/haxe/lime/GameActivity;',
            'Lorg/haxe/lime/LimeCrashHandler;',
            'Lorg/haxe/lime/LimeCrashActivity;',
            'Landroidx/activity/ComponentActivity;',
            'Landroidx/core/content/FileProvider;',
            'Lcom/google/android/material/dialog/MaterialAlertDialogBuilder;'}
        missing_classes=sorted(required_classes-definitions)
        if missing_classes:raise RuntimeError('APK is missing Android runtime classes: '+', '.join(missing_classes))
        required = ['libApplicationMain.so', 'liblime.so', 'libvlc.so', 'libc++_shared.so']
        packaged_native=[name for name in names if name.startswith('lib/') and name.endswith('.so')]
        if {path.split('/')[1] for path in packaged_native} != expected_abis:
            raise RuntimeError('Packaged native ABI set differs from requested build')
        for path in packaged_native:
            if len(path.split('/'))!=3 or path.split('/')[1] not in ['armeabi-v7a','arm64-v8a']:
                raise RuntimeError('Unexpected packaged native ABI/path: '+path)
        for abi, elf_class, machine in [('armeabi-v7a', 1, 40), ('arm64-v8a', 2, 183)]:
            if abi not in expected_abis:continue
            libraries[abi] = {}
            native_names=sorted(path.split('/')[-1] for path in packaged_native if path.split('/')[1]==abi)
            missing_native=set(required)-set(native_names)
            if missing_native:raise RuntimeError('Missing required native libraries for '+abi+': '+', '.join(sorted(missing_native)))
            for name in native_names:
                path = 'lib/' + abi + '/' + name
                data = package.read(path)
                if data[:4] != b'\x7fELF' or data[4] != elf_class or data[5] != 1 or struct.unpack_from('<H', data, 18)[0] != machine:
                    raise RuntimeError('Wrong native ELF architecture: ' + path)
                info=elf_info(data)
                if abi=='arm64-v8a' and (not info['load_alignments'] or min(info['load_alignments'])<16384):raise RuntimeError('ARM64 alignment below 16 KB: '+path)
                if not info['load_alignments'] or min(info['load_alignments'])<4096:raise RuntimeError('Invalid native page alignment: '+path)
                libraries[abi][name]={'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'elf':info,
                    'has_16kb_alignment':min(info['load_alignments'])>=16384,'required_page_alignment':16384 if abi=='arm64-v8a' else 4096}
                if name=='liblime.so':
                    lime=Path((ROOT/'.haxelib/lime/.dev').read_text().strip())
                    libraries[abi][name]['abi_check']=lime_symbols(lime/'src/lime/_internal/backend/native/NativeCFFI.hx',data,True)
                if name == 'libApplicationMain.so':
                    suffix = 'v7' if elf_class == 1 else '64'
                    built = ROOT / ('export/release/android/' + ('obj-v7' if suffix=='v7' else 'obj') + '/libApplicationMain-' + suffix + '.so')
                    if sha256(built) != libraries[abi][name]['sha256']:
                        raise RuntimeError('APK native library differs from current build: ' + path)
    return {'apk': apk.name, 'bytes': apk.stat().st_size, 'apk_sha256': sha256(apk),
            'native_libraries': libraries, 'badging': metadata.splitlines(),
            'signature_verification': signature.splitlines(), 'baseline_certificate_matches': baseline_matches,
            'certificate_sha256': current_cert[1].lower(), 'alignment_passed': True,
            'alignment_output': alignment, 'zip_crc_passed': True, 'dex_defined_classes':len(definitions),
            'required_runtime_classes':sorted(required_classes),'missing_runtime_classes':missing_classes,
            'android_execution_tested': False}

def main():
    # The standalone Android verifier imports only verify_android; it does not
    # require the PE parser used by this legacy combined Windows release check.
    from verify_windows_package import verify as verify_windows
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--pc',type=Path,default=ROOT.parent/'PC')
    parser.add_argument('--apk',type=Path,default=ROOT.parent/'Android/JSliceEngine-v2.apk')
    parser.add_argument('--baseline-apk',type=Path,default=ROOT.parent/'Android/JSliceEngine-v1.apk')
    args=parser.parse_args();app=ET.parse(ROOT/'Project.xml').getroot()
    if app.find('app').get('title')!='J-slice Engine v2' or app.find('meta').get('build-number')!='20003':raise RuntimeError('Unexpected release identity')
    current=source_inputs()['sha256'];records={}
    for target in ['windows','android-armv7','android-arm64']:
        inputs=json.loads((ROOT/'validation'/('jslice-build-inputs-'+target+'.json')).read_text())
        outcome=json.loads((ROOT/'validation'/('jslice-'+target+'-success.json')).read_text())
        if inputs['sha256']!=current or outcome.get('source_sha256')!=current or outcome.get('native_compile_and_link')!='passed' or outcome.get('build')!=20003:raise RuntimeError('Stale or failed native build: '+target)
        records[target]=outcome
    windows,passed=verify_windows(args.pc.resolve(),excluded_files={'PsychEngine.exe'})
    if not passed:raise RuntimeError('Windows verification failed: '+json.dumps(windows))
    if sha256(ROOT/'export/release/windows/obj/ApplicationMain.exe')!=windows['exe_sha256'] or records['windows']['output_sha256']!=windows['exe_sha256']:raise RuntimeError('PC executable is not the current native output')
    lime=Path((ROOT/'.haxelib/lime/.dev').read_text().strip())
    windows['lime_abi']=lime_symbols(lime/'src/lime/_internal/backend/native/NativeCFFI.hx',args.pc/'lime.ndll',False)
    android=verify_android(args.apk.resolve(),args.baseline_apk.resolve())
    imported=json.loads((ROOT/'tools/codename-imports.json').read_text())
    with zipfile.ZipFile(args.apk) as package:
        for name,entry in imported['files'].items():
            if sha256(args.pc/name)!=entry['sha256'] or hashlib.sha256(package.read('assets/'+name)).hexdigest()!=entry['sha256']:
                raise RuntimeError('Imported native resource differs in PC/APK: '+name)
        if any('codename_mods/Compatibility-Test/' in name for name in package.namelist()):
            raise RuntimeError('Obsolete test pack remains in APK')
    if (args.pc/'codename_mods/Compatibility-Test').exists():raise RuntimeError('Obsolete test pack remains in PC')
    for target,abi in [('android-armv7','armeabi-v7a'),('android-arm64','arm64-v8a')]:
        if records[target]['output_sha256']!=android['native_libraries'][abi]['libApplicationMain.so']['sha256']:raise RuntimeError('Changed APK native output: '+target)
    tests=json.loads((ROOT/'validation/jslice-test-results.json').read_text())
    if tests.get('source_sha256')!=current or tests.get('status')!='passed' or [s['name'] for s in tests.get('suites',[])]!=__import__('test_jslice_release').SUITES or any(s['status']!='passed' for s in tests['suites']):raise RuntimeError('Regression results are missing, failed or stale')
    report={'release':'J-slice Engine v2','version':'2.0.1','build_number':20003,'status':'passed',
        'verified_at':datetime.now(timezone.utc).isoformat(),'source_sha256':current,'native_builds':records,
        'windows':windows,'android':android,'test_suites':tests,
        'codename_assets':{'layout':'assets + mods','files_verified_in_both_targets':len(imported['files']),
        'source_manifest_sha256':sha256(ROOT/'tools/codename-imports.json'),'compatibility_test_pack_absent':True,
        'runtime_policy':imported['windows_runtime_policy']},
        'base':json.loads((ROOT/'validation/jslice-plus-base.json').read_text()),
        'dependency_lock':json.loads((ROOT/'tools/dependency-lock.json').read_text()),
        'physical_windows_execution_tested':False,'physical_android_execution_tested':False,
        'limits':['No physical Windows or Android gameplay test was performed.',
        'Regression harnesses use display/audio/hook doubles where documented.',
        'Third-party mod archives were not played through on this changed Plus base.',
        'Compatibility with every third-party mod and shader is not guaranteed.']}
    path=ROOT/'validation/jslice-verification.json';path.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps({'status':'passed','build':20003,'source_sha256':current,'windows_sha256':windows['exe_sha256'],'apk_sha256':android['apk_sha256'],'test_suites':len(tests['suites'])},indent=2))
if __name__=='__main__':main()

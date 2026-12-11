#!/usr/bin/env python3
"""Honest Serein Engine 2.0.1 native build preflight and mod test runner.

Does not call native outputs "built" unless the compiler actually exits successfully.
Supports --psych-mod/--codename-mod for supplied *real* mod directories.
"""
from __future__ import annotations
import argparse
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from datetime import datetime,timezone
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]


def command(cmd, timeout=1200):
    try:
        done=subprocess.run(cmd,cwd=ROOT,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                            timeout=timeout,check=False)
        return {'status':'passed' if done.returncode==0 else 'failed','exit_code':done.returncode,
                'command':cmd,'output_tail':done.stdout[-3500:]}
    except (FileNotFoundError,subprocess.TimeoutExpired) as err:
        return {'status':'blocked','reason':str(err),'command':cmd}


def present(path):return (ROOT/path).exists()


def assess(args):
    checks=[]
    def item(id,ok,detail,kind='required'):
        checks.append({'id':id,'status':'passed' if ok else ('blocked' if kind=='required' else 'warning'),
                       'detail':detail})
    item('project_xml',present('Project.xml'), 'Native Lime project')
    if present('Project.xml'):
        try:ET.parse(ROOT/'Project.xml');item('project_xml_parse',True,'Project.xml valid XML')
        except ET.ParseError as e:item('project_xml_parse',False,str(e))
    haxe=shutil.which('haxe');hxver=command(['haxe','-version'],20) if haxe else None
    item('haxe_4_3_7',bool(hxver and hxver['status']=='passed' and hxver['output_tail'].strip()=='4.3.7'),
         ('Installed Haxe: '+hxver['output_tail'].strip() if hxver else 'Haxe executable not found'))
    item('haxelib',bool(shutil.which('haxelib')),'Haxelib package manager required')
    item('neko',bool(shutil.which('neko')),'Neko executable')
    haxelib_cmd=shutil.which('haxelib')
    haxelib_list=command([haxelib_cmd,'list'],30) if haxelib_cmd else None
    has_lime=bool(haxelib_list and haxelib_list['status']=='passed' and re.search(r'(?m)^lime\s*:',haxelib_list['output_tail']))
    item('lime',has_lime,'Lime must be listed by haxelib list, not merely have haxelib installed')
    for id,p in {
        'legacy_sscript':'vendor/SScript-7.7.0/src/tea/SScript.hx',
        'codename_interpreter':'vendor/hscript-improved/hscript/Interp.hx',
        'codename_property':'vendor/hscript-improved/hscript/Property.hx',
        'codename_macro':'vendor/hscript-improved/hscript/macros/AbstractHandler.hx',
        'main_playstate':'source/states/PlayState.hx',
        'android_manifest':'source/mobile/android/template/app/src/main/AndroidManifest.xml',
        'example_mods':'example_mods',
        'mods_list':'list.txt',
        'alsoft_config':'alsoft.txt',
        'game_art_readme':'art/readme.txt',
        'modcharts_arrow':'assets/modchart/arrowShape.csv',
        'modcharts_eye':'assets/modchart/eyeShape.csv'
    }.items(): item(id,present(p),p)
    if args.modern:
        for id,p in {
            'sscript24':'vendor/SScript-24.0.0/src/serein/sscript24/SScript.hx',
            'hscript270':'vendor/hscript-2.7.0/src/serein/hscript270/Interp.hx'
        }.items(): item(id,present(p),p)
    if args.target=='android':
        for id,ok,detail in [
            ('java',bool(shutil.which('java')),'JDK 17 recommended'),
            ('gradle',bool(shutil.which('gradle')),'Gradle (or template wrapper) needed'),
            ('android_sdk',bool(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME')),'ANDROID_SDK_ROOT or ANDROID_HOME'),
            ('android_ndk',bool(os.environ.get('ANDROID_NDK_ROOT') or os.environ.get('ANDROID_NDK_HOME')),'Android NDK'),
            ('android_keystore',present('android-development.keystore'),'APK signing key')
        ]: item(id,ok,detail)
    elif args.target=='windows' and platform.system()!='Windows':
        item('mingw_cross_compiler',bool(shutil.which('x86_64-w64-mingw32-g++')),'Cross-compilation requires MinGW-w64 (or run Windows native)')
    elif args.target=='windows':
        item('msvc_cxx',bool(shutil.which('cl')),'MSVC C++ toolchain, VS2022 build tools')

    source_files=sorted((ROOT/'assets').rglob('*'))
    json_files=[p for p in source_files if p.is_file() and p.suffix.lower()=='.json']
    xml_files=[p for p in source_files if p.is_file() and p.suffix.lower()=='.xml']
    bad=[]
    for p in json_files:
        try:json.loads(p.read_text(encoding='utf-8-sig'))
        except (ValueError,UnicodeError) as e:bad.append((str(p.relative_to(ROOT)),str(e)))
    for p in xml_files:
        try:ET.parse(p)
        except ET.ParseError as e:bad.append((str(p.relative_to(ROOT)),str(e)))
    item('asset_json_xml_parse',not bad,f'Parsed {len(json_files)} JSON and {len(xml_files)} XML asset files; errors: {bad[:12]}')
    hx_scripts=sorted(p for p in source_files if p.is_file() and p.suffix=='.hx')
    psych_mod=Path(args.psych_mod).resolve() if args.psych_mod else None
    codename_mod=Path(args.codename_mod).resolve() if args.codename_mod else None
    for name,folder,required in [
        ('real_psych_mod',psych_mod,('data','scripts')),
        ('real_codename_mod',codename_mod,('songs','data'))
    ]:
        item(name,folder is not None and folder.is_dir() and any((folder/d).is_dir() for d in required),
             str(folder) if folder else 'No separate real third-party mod directory supplied',kind='optional')
    results={
        'timestamp_utc':datetime.now(timezone.utc).isoformat(),
        'project':str(ROOT),'platform':platform.platform(),'target':args.target,
        'tests':checks,
        'assets':{'haxe_scripts':len(hx_scripts),'json':len(json_files),'xml':len(xml_files)},
        'external_real_mods_available':bool(psych_mod and codename_mod),
        'native_build':{'status':'not_attempted'},'java_mod_import':{'status':'not_attempted'},
        'haxe_script_tests':{'status':'not_attempted'},
        'gameplay_test':{'status':'not_attempted','reason':'Requires built and launched EXE/APK and mod loading logs'}
    }
    if not args.skip_java:
        results['java_mod_import']=command([sys.executable,str(ROOT/'tools/test_mod_archive.py')],120)
    blockers=[v for v in checks if v['status']=='blocked']
    if args.run_haxe_tests:
        if haxe and not any(v['id'].startswith('codename_') and v['status']=='blocked' for v in checks):
            outcomes=[]
            for name in ['test_codename_supplied_scripts.py','test_codename_scripts.py',
                         'test_mod_runtime.py','test_pslice_song_paths.py']:
                outcomes.append({'suite':name,**command([sys.executable,str(ROOT/'tools'/name)],300)})
            if psych_mod and codename_mod and psych_mod.is_dir() and codename_mod.is_dir():
                outcomes.append({'suite':'test_real_mod_files.py',**command(
                    [sys.executable,str(ROOT/'tools/test_real_mod_files.py'),str(psych_mod),str(codename_mod)],300)})
            results['haxe_script_tests']={'status':'completed','suites':outcomes}
        else:results['haxe_script_tests']={'status':'blocked','reason':'Haxe or Codename runtime dependencies missing'}
    if args.build:
        if blockers:results['native_build']={'status':'blocked','reason':[v['id'] for v in blockers]}
        else:
            cmd=['haxelib','run','lime','build',args.target,'-release']
            if args.modern: cmd+=['-D','SEREIN_MODERN_SCRIPTS']
            results['native_build']=command(cmd,7200)
    if blockers:results['status']='BUILD_BLOCKED'
    elif results['native_build']['status']=='passed':results['status']='COMPILED_UNTESTED_IN_GAME'
    else:results['status']='PREFLIGHT_PASSED_BUILD_NOT_RUN'
    if args.json:Path(args.json).write_text(json.dumps(results,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print(json.dumps({'status':results['status'],'failed_preflight':[v for v in checks if v['status']=='blocked'],
                      'optional_warnings':[v for v in checks if v['status']=='warning'],
                      'java_mod_import':results['java_mod_import'],
                      'native_build':results['native_build'],'haxe_script_tests':results['haxe_script_tests']},indent=2,ensure_ascii=False))
    return 2 if blockers else 0

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--target',choices=['windows','android','linux'],default='windows')
    ap.add_argument('--modern',action='store_true')
    ap.add_argument('--psych-mod');ap.add_argument('--codename-mod')
    ap.add_argument('--run-haxe-tests',action='store_true');ap.add_argument('--build',action='store_true')
    ap.add_argument('--skip-java',action='store_true');ap.add_argument('--json')
    raise SystemExit(assess(ap.parse_args()))

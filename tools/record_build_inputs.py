#!/usr/bin/env python3
"""Record source inputs after successful Haxe generation for one native target."""
import argparse,hashlib,json,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def source_inputs():
    files=set((ROOT/'source').rglob('*.hx'))
    files.update((ROOT/'backends').rglob('*.hx'))
    files.add(ROOT/'tools/preview5-backends.lock.json')
    files.add(ROOT/'tools/setup_deps.py')
    files.update((ROOT/'shared').rglob('*.hx'))
    for folder in ['vendor/SScript-7.7.0','vendor/hscript-improved']:files.update((ROOT/folder).rglob('*.hx'))
    files.update((ROOT/'source/mobile/android').rglob('*.java'))
    files.update((ROOT/'source/mobile/android').rglob('*.xml'))
    files.update(p for p in (ROOT/'assets').rglob('*') if p.is_file())
    files.update(p for p in (ROOT/'art/icons').rglob('*') if p.is_file())
    files.add(ROOT/'tools/codename-runtime-imports.json')
    files.update(ROOT/name for name in ['Project.xml','list.txt','source/mobile/include_android.xml',
        'tools/windows/ApplicationMain.rc','tools/windows/ApplicationMain.ico',
        'tools/dependency-lock.json','tools/android-build-lock.json','tools/hxcpp-android-config.xml'])
    files.update((ROOT/'tools/dependency-patches').glob('*.patch'))
    files=sorted(files)
    entries={p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
    digest=hashlib.sha256(json.dumps(entries,sort_keys=True,separators=(',',':')).encode()).hexdigest()
    return {'sha256':digest,'files':entries}

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('target',choices=['windows','android-armv7','android-arm64']);args=parser.parse_args()
    data=source_inputs();data['target']=args.target;data['recorded_at_ns']=time.time_ns()
    out=ROOT/'validation'/('jslice-build-inputs-'+args.target+'.json');out.parent.mkdir(exist_ok=True)
    out.write_text(json.dumps(data,indent=2)+'\n');print(args.target,data['sha256'])

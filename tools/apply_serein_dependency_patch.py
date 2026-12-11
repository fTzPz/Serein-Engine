#!/usr/bin/env python3
"""Apply the Serein script bridge to an extracted J-slice Source tree.
Atomic backup-first edits. Refuses unknown source versions or conflicting edits.
Not a compiler or native build system.
"""
from pathlib import Path
import argparse
import json
import shutil
import sys
import tempfile
import os


def patch(file:Path, transformations:list[tuple[str,str,str]], check:bool=False):
    if not file.is_file(): raise RuntimeError('Missing source: '+str(file))
    raw=file.read_bytes()
    text=raw.decode('utf-8-sig')
    original=text
    for label,old,new in transformations:
        if old == new: continue
        if new in text:
            print('ALREADY:',label)
            continue
        count=text.count(old)
        if count!=1: raise RuntimeError(f'{file.name}: {label}: expected exactly one anchor, got {count}')
        text=text.replace(old,new,1)
        print('APPLY:',file.name,label)
    if text==original or check: return text!=original
    backup=file.with_name(file.name+'.before-serein-runtime')
    if not backup.exists(): shutil.copy2(file,backup)
    fd,tmp=tempfile.mkstemp(prefix='.serein-patch-',dir=file.parent)
    try:
        with os.fdopen(fd,'wb') as f:
            f.write((b'\xef\xbb\xbf' if raw.startswith(b'\xef\xbb\xbf') else b'') + text.encode('utf-8'))
        os.replace(tmp,file)
    finally:
        if os.path.exists(tmp): os.remove(tmp)
    return True


def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--project',required=True)
    ap.add_argument('--check',action='store_true')
    args=ap.parse_args()
    root=Path(args.project).resolve()
    if (root/'Source'/'Project.xml').is_file():root=root/'Source'
    xml=root/'Project.xml'
    if not xml.is_file():sys.exit('STOP: no Project.xml')
    tasks={
        xml:[
            ('add distinct modern script classpaths',
             '\t<classpath name="vendor/hscript-improved" if="HSCRIPT_ALLOWED" />',
             '\t<classpath name="vendor/hscript-improved" if="HSCRIPT_ALLOWED" />\n'
             '\t<!-- Optional relocated libraries, zero collision with Codename hscript. -->\n'
             '\t<classpath name="vendor/SScript-24.0.0/src" if="SEREIN_MODERN_SCRIPTS" />\n'
             '\t<classpath name="vendor/hscript-2.7.0/src" if="SEREIN_MODERN_SCRIPTS" />\n'
             '\t<define name="SEREIN_SSCRIPT24" if="SEREIN_MODERN_SCRIPTS" />\n'
             '\t<define name="SEREIN_HSCRIPT270" if="SEREIN_MODERN_SCRIPTS" />'),
        ],
        root/'source'/'backend'/'LegacyCompat.hx':[
            ('recognize opt-in script extensions',
             "'.hxc', '.sscript'];", "'.hxc', '.sscript', '.sscript24', '.hscript270'];"),
        ],
        root/'source'/'states'/'PlayState.hx':[
            ('route Psych gameplay scripts',
             'newScript = new HScript(null, file);',
             'newScript = psychlua.SereinScriptRuntime.create(file);'),
            ('prevent duplicate non-Iris script loads',
             'if (Iris.instances.exists(scriptToLoad)) return false;',
             'if (Iris.instances.exists(scriptToLoad)) return false;\n'
             '\t\t\tfor (script in hscriptArray) if (script != null && script.filePath == scriptToLoad) return false;'),
        ],
        root/'source'/'states'/'LoadingState.hx':[
            ('route LoadingState optional scripts',
             'hscript = new HScript(null, scriptPath);',
             'hscript = psychlua.SereinScriptRuntime.create(scriptPath);'),
        ],
        root/'source'/'psychlua'/'CustomState.hx':[
            ('route CustomState optional scripts',
             'var newScript:HScript = new HScript(null, path);',
             'var newScript:HScript = psychlua.SereinScriptRuntime.create(path);'),
        ],
        root/'source'/'backend'/'MusicBeatState.hx':[
            ('route MusicBeatState companion scripts',
             'companionScript = new HScript(null, path);',
             'companionScript = psychlua.SereinScriptRuntime.create(path);'),
            ('route MusicBeatState global scripts',
             'globalScript = new HScript(null, scriptPath, null, true);',
             # Manual mode must remain Iris to preserve global-variable setup.
             'globalScript = new HScript(null, scriptPath, null, true);'),
        ],
        root/'source'/'backend'/'MusicBeatSubstate.hx':[
            ('route MusicBeatSubstate companion scripts',
             'companionScript = new HScript(null, path);',
             'companionScript = psychlua.SereinScriptRuntime.create(path);'),
        ],
        root/'source'/'backend'/'ScriptableState.hx':[
            ('route ScriptableState scripts',
             '_script = new HScript(null, path);',
             '_script = psychlua.SereinScriptRuntime.create(path);'),
        ],
        root/'source'/'backend'/'ScriptableSubstate.hx':[
            ('route ScriptableSubstate scripts',
             '_script = new HScript(null, path);',
             '_script = psychlua.SereinScriptRuntime.create(path);'),
        ],
        root/'source'/'psychlua'/'SScriptAdapter.hx':[
            ('retain old Tea with explicit diagnostics',
             '/** Execute .sscript files through the actual interpreter from Psych 0.7.3. */',
             '/** Legacy .sscript files use Tea 7.7; modern scripts use SScript24Adapter. */'),
        ],
    }
    # First validate ALL anchors, before writing anything.
    for file, edits in tasks.items():
        if not file.is_file():sys.exit(f'STOP: missing {file}')
        text=file.read_text(encoding='utf-8-sig')
        for label,old,new in edits:
            if old==new: continue
            if new in text:continue
            if text.count(old)!=1:sys.exit(f'STOP: {file}: {label}: expected one anchor, got {text.count(old)}')
    modifications=[]
    for file,edits in tasks.items():
        if patch(file,edits,check=args.check):modifications.append(str(file.relative_to(root)))
    status={'status':'CHECK_ONLY' if args.check else 'SOURCE_PATCHED_NOT_COMPILED',
            'changed_files':modifications,
            'profile':'legacy default; modern with -D SEREIN_MODERN_SCRIPTS',
            'note':'Codename path remains independent and unchanged'}
    if not args.check:
        (root/'tools').mkdir(parents=True, exist_ok=True)
        (root/'tools'/'serein-runtime-patch-result.json').write_text(json.dumps(status,indent=2)+'\n',encoding='utf8')
    print(json.dumps(status,indent=2))

if __name__=='__main__':main()

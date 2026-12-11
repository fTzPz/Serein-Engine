#!/usr/bin/env python3
"""Stage and verify imported native resources in the standard assets/mods layout."""
from pathlib import Path
import hashlib,json,shutil,sys
from codename_resource_manifest import load_manifest
ROOT=Path(__file__).resolve().parents[1]

def stage(destination,pack=None):
    target=Path(destination).resolve()
    source=Path(pack).resolve() if pack else ROOT
    report=load_manifest(source)
    for name,entry in report['files'].items():
        original=source/name
        if not original.is_file() or hashlib.sha256(original.read_bytes()).hexdigest()!=entry['sha256']:
            raise RuntimeError('Imported source differs: '+name)
        copied=target/name
        if original.resolve()!=copied.resolve():
            copied.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(original,copied)
        if hashlib.sha256(copied.read_bytes()).hexdigest()!=entry['sha256']:
            raise RuntimeError('Codename resource mismatch: '+name)
    obsolete=target/'codename_mods/Compatibility-Test'
    if obsolete.is_dir():shutil.rmtree(obsolete)
    old_readme=target/'codename_mods/README_RU.txt'
    if old_readme.exists():old_readme.unlink()
    old_folder=target/'codename_mods'
    if old_folder.exists() and not any(old_folder.iterdir()):old_folder.rmdir()
    print('Verified',len(report['files']),'native Codename files in assets/ and mods/',
          'including',len(report.get('local_resource_edits',{})),'reviewed local shader edits')

if __name__=='__main__':
    if len(sys.argv)<2:raise SystemExit('Usage: stage_codename_resources.py BUILD_FOLDER [SOURCE_FOLDER]')
    stage(sys.argv[1],sys.argv[2] if len(sys.argv)>2 else None)

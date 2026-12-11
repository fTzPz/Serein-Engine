#!/usr/bin/env python3
"""Install Serein source-only script-runtime patch into an extracted source project."""
from pathlib import Path
import argparse
import hashlib
import shutil
import subprocess
import sys

ROOT=Path(__file__).resolve().parent
OVERLAY=ROOT/'overlay/Source'
FILES=[
  'source/psychlua/SereinScriptRuntime.hx',
  'source/psychlua/SScript24Adapter.hx',
  'source/psychlua/HScript270Adapter.hx',
  'tools/serein_restore_dependencies.py',
  'tools/apply_serein_dependency_patch.py',
]

def main():
    p=argparse.ArgumentParser()
    p.add_argument('--project',required=True,help='Extracted J-slice 2.0.1 Source directory')
    p.add_argument('--check',action='store_true')
    a=p.parse_args()
    dest=Path(a.project).resolve()
    if (dest/'Source'/'Project.xml').is_file():dest=dest/'Source'
    if not (dest/'Project.xml').is_file():sys.exit('STOP: missing Source/Project.xml')
    for name in FILES:
        src=OVERLAY/name
        dst=dest/name
        if dst.exists() and hashlib.sha256(src.read_bytes()).digest()!=hashlib.sha256(dst.read_bytes()).digest():
            sys.exit('STOP: refusing to overwrite different file: '+str(dst))
    # Check before any copies/changes.
    cp=subprocess.run([sys.executable,str(OVERLAY/'tools/apply_serein_dependency_patch.py'),
                       '--project',str(dest),'--check'])
    if cp.returncode:sys.exit(cp.returncode)
    if a.check:
        print('CHECK PASSED: no files modified')
        return
    for name in FILES:
        src=OVERLAY/name
        dst=dest/name
        dst.parent.mkdir(parents=True,exist_ok=True)
        if not dst.exists():shutil.copy2(src,dst)
    cp=subprocess.run([sys.executable,str(dest/'tools/apply_serein_dependency_patch.py'),
                       '--project',str(dest)])
    if cp.returncode:sys.exit(cp.returncode)
    print('SOURCE PATCH INSTALLED. Dependencies NOT downloaded and EXE/APK NOT built.')
    print('NEXT: python tools/serein_restore_dependencies.py --project . --install')

if __name__=='__main__':main()

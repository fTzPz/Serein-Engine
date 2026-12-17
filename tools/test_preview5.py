#!/usr/bin/env python3
"""Exercise the actual shared library and the platform-independent touch queue."""
from pathlib import Path
import tempfile
import shutil
import subprocess

root = Path(__file__).resolve().parents[1]
for libraries in ([], ['-lib', 'moonchart']):
    with tempfile.TemporaryDirectory() as work:
        dest=Path(work)/'mobile/input/QuickTapQueue.hx'
        dest.parent.mkdir(parents=True)
        shutil.copyfile(root/'source/mobile/input/QuickTapQueue.hx',dest)
        subprocess.run(['haxe','-cp','shared','-cp','tests','-cp',work,*libraries,
                        '--run','PreviewRulesTest',work],cwd=root,check=True)

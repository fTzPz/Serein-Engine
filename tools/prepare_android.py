#!/usr/bin/env python3
"""Rebuild pinned ARM64 Lime when 16 KB segment alignment is needed."""
from pathlib import Path
import subprocess
from native_checks import elf_info,lime_symbols
ROOT=Path(__file__).resolve().parents[1]
def lib(n):return Path((ROOT/'.haxelib'/n/'.dev').read_text().strip())
p=lib('hxcpp')/'toolchain/android-toolchain-clang.xml'
if '-Wl,-z,max-page-size=16384' not in p.read_text():
    raise RuntimeError('Restore the checked Android 16 KB hxcpp patch with tools/setup_deps.py hxcpp')
lime=lib('lime');native=lime/'ndll/Android/liblime-64.so'
if min(elf_info(native.read_bytes())['load_alignments'])<16384:subprocess.run(['haxelib','run','hxcpp','Build.xml','-Dandroid','-DHXCPP_ARM64','-DPLATFORM=android-23'],cwd=lime/'project',check=True)
if min(elf_info(native.read_bytes())['load_alignments'])<16384:raise RuntimeError('ARM64 Lime is not 16 KB aligned')
lime_symbols(lime/'src/lime/_internal/backend/native/NativeCFFI.hx',native.read_bytes(),True)
print('ARM64 Lime 16 KB alignment verified')

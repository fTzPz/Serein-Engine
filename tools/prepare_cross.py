#!/usr/bin/env python3
"""Small documented Linux -> Windows adaptations for the pinned build tools."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]

def lib(name):
    base=ROOT/'.haxelib'/name.replace('.',',')
    return Path((base/'.dev').read_text().strip())

def patch(path,old,new):
    source=path.read_text()
    if new in source:return
    if old not in source:raise RuntimeError('Unexpected dependency version: '+str(path))
    path.write_text(source.replace(old,new))

if __name__=='__main__':
    lime=lib('lime')
    patch(lime/'tools/platforms/WindowsPlatform.hx',
          'project.targetFlags.exists("neko") || project.target != cast System.hostPlatform',
          'project.targetFlags.exists("neko") || (project.target != (cast System.hostPlatform) && !project.targetFlags.exists("mingw"))')
    patch(lime/'src/lime/system/System.hx','_declspec(dllexport) unsigned long','__declspec(dllexport) unsigned long')
    patch(lime/'src/lime/system/System.hx','_declspec(dllexport) int','__declspec(dllexport) int')
    patch(lib('hxcpp')/'toolchain/mingw-toolchain.xml',
          '<flag value="--enable-auto-import"/>','<flag value="-Wl,--enable-auto-import"/>')
    patch(lib('hxcpp')/'toolchain/mingw-toolchain.xml',
          '<set name="HXCPP_MINGW_EXE" value="g++.exe" unless="HXCPP_MINGW_EXE"/>',
          '<set name="HXCPP_MINGW_EXE" value="g++.exe" unless="HXCPP_MINGW_EXE"/>\n<set name="HXCPP_MINGW_RC_EXE" value="windres" unless="HXCPP_MINGW_RC_EXE"/>')
    patch(lib('hxcpp')/'toolchain/mingw-toolchain.xml',
          '<objdir value="obj/mingw${OBJEXT}/"/>',
          '<objdir value="obj/mingw${OBJEXT}/"/>\n  <rcexe name="${HXCPP_MINGW_RC_EXE}"/>\n  <rcext value=".res"/>\n  <rcflag value="-Ocoff"/>')
    patch(lib('hxcpp')/'toolchain/mingw-toolchain.xml',
          '<rcflag value="-Ocoff"/>',
          '<rcflag value="-Ocoff"/>\n  <rcflag value="--preprocessor=${MINGW_ROOT}/bin/x86_64-w64-mingw32-gcc-posix" if="MINGW_ROOT"/>\n  <rcflag value="--preprocessor-arg=-E" if="MINGW_ROOT"/>\n  <rcflag value="--preprocessor-arg=-xc-header" if="MINGW_ROOT"/>\n  <rcflag value="--preprocessor-arg=-DRC_INVOKED" if="MINGW_ROOT"/>')
    patch(lib('hxcpp')/'toolchain/android-toolchain-clang.xml','-Wl,-z,max-page-size=4096','-Wl,-z,max-page-size=16384')
    subprocess.run(['haxe','tools.hxml'],cwd=lime/'tools',check=True)

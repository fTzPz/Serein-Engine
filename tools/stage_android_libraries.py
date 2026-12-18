#!/usr/bin/env python3
"""Stage the compiled engine and its pinned native libraries for both Android ABIs."""
import argparse
from android_config import add_abi, selected_abis
import os
from pathlib import Path
import shutil

ROOT=Path(__file__).resolve().parents[1]
def lib(name):
    return Path((ROOT/'.haxelib'/name.replace('.',',')/'.dev').read_text().strip())

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    add_abi(parser)
    abis=selected_abis(parser.parse_args().abi)
    ndk=Path(os.environ['ANDROID_NDK_ROOT'])
    host=next((ndk/'toolchains/llvm/prebuilt').iterdir())
    for abi,suffix,triple in [('armeabi-v7a','v7','arm-linux-androideabi'),('arm64-v8a','64','aarch64-linux-android')]:
        if abi not in abis:continue
        output=ROOT/'export/release/android/bin/app/src/main/jniLibs'/abi
        output.mkdir(parents=True,exist_ok=True)
        files={
            'libApplicationMain.so':ROOT/f'export/release/android/{"obj-v7" if suffix=="v7" else "obj"}/libApplicationMain-{suffix}.so',
            'liblime.so':lib('lime')/f'ndll/Android/liblime-{suffix}.so',
            'libvlc.so':lib('hxvlc')/f'project/vlc/lib/Android/libvlc-{suffix}.so',
            'libc++_shared.so':host/f'sysroot/usr/lib/{triple}/libc++_shared.so'}
        for name,source in files.items():
            if not source.is_file():raise FileNotFoundError(source)
            shutil.copyfile(source,output/name)
        print('Staged',abi)

if __name__=='__main__':main()

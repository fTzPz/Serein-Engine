#!/usr/bin/env python3
"""Restore official native build tools into an isolated task directory."""
from pathlib import Path
import concurrent.futures, hashlib, os, stat, subprocess, tarfile, time, urllib.request, zipfile

ROOT = Path(os.environ.get('SEREIN_TOOLS', '/tmp/jslice-v2-toolchains'))
DOWNLOADS = ROOT / 'downloads'
DOWNLOADS.mkdir(parents=True, exist_ok=True)

def install(item):
    name, url, kind = item
    dest = DOWNLOADS / name
    if not dest.exists():
        urllib.request.urlretrieve(url, dest)
    if name == 'android-ndk-r27d-linux.zip':
        assert hashlib.sha1(dest.read_bytes()).hexdigest() == '22105e410cf29afcf163760cc95522b9fb981121'
    print('Downloaded', name, dest.stat().st_size, flush=True)
    if kind == 'tar':
        installed = ROOT / 'haxe_20250509143529_e0b355c' / 'haxe'
        if not installed.is_file() or subprocess.check_output([str(installed), '--version'], text=True).strip() != '4.3.7':
            with tarfile.open(dest) as archive:
                archive.extractall(ROOT, filter='data')
    else:
        target = ROOT if kind in ('ndk', 'gradle') else ROOT/'sdk' if kind == 'platform-tools' else ROOT / 'sdk' / ('build-tools' if kind == 'build-tools' else 'platforms')
        target.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(dest) as archive:
            top = archive.namelist()[0].split('/')[0]
            for info in archive.infolist():
                path = target / info.filename
                if stat.S_ISLNK(info.external_attr >> 16):
                    path.parent.mkdir(parents=True, exist_ok=True)
                    if not path.exists():
                        path.symlink_to(archive.read(info).decode())
                else:
                    archive.extract(info, target)
                    if not info.is_dir():
                        os.chmod(path, (info.external_attr >> 16) & 0o777 or 0o644)
                        original_time=time.mktime((*info.date_time,0,0,-1))
                        os.utime(path,(original_time,original_time))
            if kind in ('build-tools', 'platform'):
                final = target / ('36.0.0' if kind == 'build-tools' else 'android-36')
                if not final.exists(): (target / top).rename(final)
    print('Installed', name, flush=True)

items = [
 ('haxe-4.3.7-linux64.tar.gz', 'https://github.com/HaxeFoundation/haxe/releases/download/4.3.7/haxe-4.3.7-linux64.tar.gz', 'tar'),
 ('android-ndk-r27d-linux.zip', 'https://dl.google.com/android/repository/android-ndk-r27d-linux.zip', 'ndk'),
 ('build-tools_r36_linux.zip', 'https://dl.google.com/android/repository/build-tools_r36_linux.zip', 'build-tools'),
 ('platform-36_r02.zip', 'https://dl.google.com/android/repository/platform-36_r02.zip', 'platform'),
 ('platform-tools-latest-linux.zip', 'https://dl.google.com/android/repository/platform-tools-latest-linux.zip', 'platform-tools'),
 ('gradle-8.11.1-bin.zip', 'https://services.gradle.org/distributions/gradle-8.11.1-bin.zip', 'gradle')
]
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
    list(pool.map(install, items))

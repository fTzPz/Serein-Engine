#!/usr/bin/env python3
"""Install the pinned Linux x86-64 Android/Haxe toolchain without system changes.

Requires Python 3.12+ and git. Downloads come
only from the URLs and integrity hashes in android-build-lock.json.
"""
import argparse
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import tarfile
import tempfile
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
LOCK = json.loads((ROOT / 'tools/android-build-lock.json').read_text())


def check_archive(path, spec):
    if 'size' in spec and path.stat().st_size != spec['size']:
        raise RuntimeError('Archive size mismatch: ' + path.name)
    digest = hashlib.new(spec['hash'])
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(8 * 1024 * 1024), b''):
            digest.update(block)
    if digest.hexdigest() != spec['checksum']:
        raise RuntimeError('Archive checksum mismatch: ' + path.name)


def extract_archive(archive, destination, kind):
    # Stage first; reject path/link traversal before installing a single-root archive.
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='serein-tool-', dir=destination.parent) as temporary:
        stage = Path(temporary)
        if kind == 'tar.gz':
            with tarfile.open(archive) as source:
                source.extractall(stage, filter='data')
        else:
            with zipfile.ZipFile(archive) as source:
                for entry in source.infolist():
                    relative = Path(entry.filename)
                    if relative.is_absolute() or '..' in relative.parts:
                        raise RuntimeError('Unsafe archive member: ' + entry.filename)
                    output = stage / relative
                    if entry.is_dir():
                        output.mkdir(parents=True, exist_ok=True)
                        continue
                    output.parent.mkdir(parents=True, exist_ok=True)
                    mode = entry.external_attr >> 16
                    if stat.S_ISLNK(mode):
                        link = source.read(entry).decode('utf-8')
                        resolved = (output.parent / link).resolve()
                        if stage.resolve() not in resolved.parents:
                            raise RuntimeError('Unsafe archive link: ' + entry.filename)
                        output.symlink_to(link)
                    else:
                        if stage.resolve() not in output.resolve().parents:
                            raise RuntimeError('Archive member traverses a link: ' + entry.filename)
                        with source.open(entry) as src, output.open('wb') as dst:
                            shutil.copyfileobj(src, dst, 1024 * 1024)
                        if mode:
                            output.chmod(mode & 0o777)
        roots = list(stage.iterdir())
        if len(roots) != 1 or not roots[0].is_dir():
            raise RuntimeError('Expected one toolchain archive root')
        if destination.exists():
            if any(destination.iterdir()):
                raise RuntimeError('Refusing to replace an incomplete nonempty toolchain: ' + str(destination))
            destination.rmdir()
        shutil.move(str(roots[0]), destination)


def install(name, root, verify_only=False):
    spec = LOCK['downloads'][name]
    destination = root / spec['destination']
    if (destination / spec['required_file']).is_file():
        return name + ': installed at ' + str(destination)
    if verify_only:
        raise RuntimeError('Missing toolchain component: ' + name)
    cache = root / 'downloads'
    cache.mkdir(parents=True, exist_ok=True)
    archive = cache / spec['url'].rsplit('/', 1)[-1]
    if not archive.is_file():
        partial = archive.with_name(archive.name + '.partial')
        print('Downloading ' + name, flush=True)
        request = urllib.request.Request(spec['url'], headers={'User-Agent': 'Serein-Android-bootstrap'})
        with urllib.request.urlopen(request, timeout=120) as src, partial.open('wb') as dst:
            shutil.copyfileobj(src, dst, 1024 * 1024)
        check_archive(partial, spec)
        os.replace(partial, archive)
    else:
        check_archive(archive, spec)
    extract_archive(archive, destination, spec['format'])
    if not (destination / spec['required_file']).is_file():
        raise RuntimeError('Archive did not contain required component: ' + name)
    (destination / 'serein-download.json').write_text(json.dumps(spec, indent=2) + '\n')
    return name + ': installed at ' + str(destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT / '.toolchain')
    parser.add_argument('--verify', action='store_true', help='Report installed components without downloading')
    parser.add_argument('--build-only', action='store_true', help='Skip platform-tools, which are only needed for device testing')
    parser.add_argument('--workers', type=int, default=3)
    args = parser.parse_args()
    args.root = args.root.resolve()
    components = [name for name in LOCK['downloads'] if not (args.build_only and name == 'platform-tools')]
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        futures = [pool.submit(install, name, args.root, args.verify) for name in components]
        for future in futures:
            print(future.result(), flush=True)
    print('Next: source tools/env_android.sh ' + str(args.root))


if __name__ == '__main__':
    main()

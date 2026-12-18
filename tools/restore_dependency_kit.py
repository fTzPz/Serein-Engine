#!/usr/bin/env python3
"""Restore the locked Git snapshots from a private Serein offline library kit."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / 'tools'
LOCK = json.loads((TOOLS / 'dependency-lock.json').read_text())
RAPID = 'hxdiscord_rpc-rapidjson'


def git(folder, *args, **kwargs):
    return subprocess.run(['git', *args], cwd=folder, check=True, **kwargs)


def output(folder, *args):
    return git(folder, *args, stdout=subprocess.PIPE).stdout.decode().strip()


def targets(base):
    for name, spec in LOCK.items():
        dest = base / name.replace('.', ',') / 'pinned'
        yield name, dest, spec['commit']
        if name == 'hxdiscord_rpc':
            entry = output(dest, 'ls-tree', spec['commit'], 'project/rapidjson').split()
            if entry[:2] != ['160000', 'commit']:
                raise ValueError('RapidJSON gitlink missing')
            yield RAPID, dest / 'project/rapidjson', entry[2]


def restore(path):
    final = ROOT / '.haxelib'
    if final.exists() and any(final.iterdir()):
        raise RuntimeError('Use a clean checkout with no populated .haxelib')
    with tempfile.TemporaryDirectory(dir=ROOT) as temp, zipfile.ZipFile(path) as archive:
        work = Path(temp)
        base = work / 'libs'
        inventory = json.loads(archive.read('inventory.json'))
        if set(inventory) != set(LOCK) | {RAPID}:
            raise ValueError('Unexpected kit inventory')
        if json.loads(archive.read('tools/dependency-lock.json')) != LOCK:
            raise ValueError('Kit and working tree have different locks')
        for name, dest, commit in targets(base):
            spec = inventory[name]
            if spec['commit'] != commit:
                raise ValueError('Wrong commit for ' + name)
            pack = work / 'input.pack'
            with archive.open('packs/' + name + '.pack') as src, pack.open('wb') as out:
                shutil.copyfileobj(src, out)
            with pack.open('rb') as stream:
                if hashlib.file_digest(stream, 'sha256').hexdigest() != spec['sha256']:
                    raise ValueError('Corrupt ' + name)
            dest.mkdir(exist_ok=True, parents=True)
            git(dest, 'init', '-q')
            with pack.open('rb') as stream:
                git(dest, 'index-pack', '--stdin', stdin=stream, stdout=subprocess.DEVNULL)
            pack.unlink()
            (dest / '.git/shallow').write_text(commit + '\n')
            if name in LOCK:
                git(dest, 'remote', 'add', 'origin', LOCK[name]['url'])
            git(dest, 'checkout', '-q', '--detach', commit)
            if output(dest, 'rev-parse', 'HEAD') != commit:
                raise ValueError('Checkout failed for ' + name)
        base.rename(final)
    subprocess.run([sys.executable, str(TOOLS / 'setup_deps.py')], cwd=ROOT, check=True)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('archive', type=Path)
    restore(cli.parse_args().archive.resolve())

#!/usr/bin/env python3
"""Verify the supplied native kit and restore losslessly compressed large files."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--verify-only', action='store_true', help='Verify stored bytes without creating decoded files')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    entries = json.loads((root / 'provenance/native-files.json').read_text(encoding='utf-8-sig'))
    restored = 0
    verified = 0
    for entry in entries:
        if entry.get('directory'):
            continue
        target = (root / entry['repository_path']).resolve()
        stored = (root / entry.get('stored_path', entry['repository_path'])).resolve()
        if not target.is_relative_to(root) or not stored.is_relative_to(root):
            raise RuntimeError('Native manifest path escapes the checkout')
        encoded = entry.get('storage_encoding') == 'gzip'
        if encoded:
            with stored.open('rb') as handle:
                if hashlib.file_digest(handle, 'sha256').hexdigest() != entry['stored_sha256']:
                    raise RuntimeError('Compressed payload hash mismatch: ' + entry['path'])
        temporary = None
        output = None
        if encoded and not args.verify_only and not target.exists():
            temporary = target.with_name(target.name + '.restore-tmp')
            target.parent.mkdir(parents=True, exist_ok=True)
            output = temporary.open('xb')
        digest, size = hashlib.sha256(), 0
        try:
            opener = gzip.open if encoded else open
            with opener(stored, 'rb') as handle:
                while chunk := handle.read(1024 * 1024):
                    digest.update(chunk)
                    size += len(chunk)
                    if output:
                        output.write(chunk)
        finally:
            if output:
                output.close()
        if size != entry['size'] or digest.hexdigest() != entry['sha256']:
            raise RuntimeError('Decoded native payload differs: ' + entry['path'])
        if encoded and target.exists():
            with target.open('rb') as handle:
                if hashlib.file_digest(handle, 'sha256').hexdigest() != entry['sha256']:
                    raise RuntimeError('Refusing to overwrite an existing different file: ' + entry['path'])
        if temporary:
            temporary.rename(target)
            restored += 1
        verified += 1
    print(f'Verified {verified} native files; restored {restored} compressed payloads.')


if __name__ == '__main__':
    main()

"""Check plain-text identifiers in native libraries and distribution archives.

The lists hold SHA-256 of lowercase ASCII tokens to keep the excluded strings
out of source and reports. They are regression tests, not secrets. Check both
byte strings and wide strings. Third-party notices and credits stay intact.
"""
import argparse
import gzip
import hashlib
import os
from pathlib import Path
import re
import subprocess
import zipfile

# Legacy account names and workstation identifiers.
EXCLUDED = {
    'ec5fa0ae0b4d71d4ff769f61e08eb5e93ab8295c13dbfc2ec6e27293d9537993',
    '7582582103b851d05cc0e187615ecc1e2e73e6a1f0c6c8d92073fa187b5140ff',
    'd6ccf7a24ce9ebfc9b003b0721b092a6bb897a433e07a293398e37f8eb65b188',
    '940dd5b1287dbda86e9e131dc76101dc64552ea3c340955925488cf920281e6c',
}
ACCOUNTS = EXCLUDED.copy()
# Tool identifiers excluded from project text and distribution metadata.
EXCLUDED.update({
    '60965168ce762e949600281ba6d01fee136e5b6e8257b1f216f9025ed324474c',
    'c857d09db23e6822e3600bc06ad8d58f92ed62bc8efd81c753f77048662cb97d',
    '57de4cf40144bdf7d00010f2f5557a7d642c2b9705309bfade167dd313e2ca93',
    '3ea125d0bff386e6754b3782b300016fc79a9cf8f8669c0a5c3db64467ddb681',
    '6f7ac1823da81d2e52d1a1549ee69c85bbf8bb56d06682849e7c09da2785ce3b',
    '5d72436256ada53828b51895a94bb8489e9f1ac4fe937a8024ef1594e7045ff6',
    '7d3194f79e645c42e4396dda38be04766810ec6a00d00aced3ffc2a0a1f1a9ef',
})

TOKEN = re.compile(rb'[a-z0-9]{5,}')
WIDE = re.compile(rb'(?:[\x20-\x7e]\x00){5,}')
EMAIL = re.compile(rb'[a-z0-9._%+-]{1,64}@[a-z0-9.-]{1,120}\.[a-z]{2,20}')


def matches(data, owner):
    # Bound scan cost for media and do not print matching contact information.
    lower = data.lower()
    if owner and owner in lower:
        return 'repository identifier'
    if b'@' in lower and b'serein' in lower:
        for index in (m.start() for m in re.finditer(b'@', lower)):
            window = lower[max(0, index-64):index+144]
            if b'serein' in window and any(b'serein' in addr for addr in EMAIL.findall(window)):
                return 'project contact'
    for word in set(TOKEN.findall(lower)):
        if len(word) <= 8:
            digest = hashlib.sha256(word).hexdigest()
            if digest in ACCOUNTS:
                return 'legacy account'
            if digest in EXCLUDED:
                return 'tool identifier'
    return None


def inspect(stream, owner):
    tail = b''
    while chunk := stream.read(2 ** 20):
        data = tail + chunk
        match = matches(data, owner)
        if match:
            return match
        if b'\x00' in data:
            wide = b' '.join(m.group()[::2] for m in WIDE.finditer(data))
            match = matches(wide, owner)
            if match:
                return match
        tail = data[-512:]
    return False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('paths', nargs='*', type=Path)
    parser.add_argument('--tracked', action='store_true', help='inspect the current Git working tree')
    parser.add_argument('--inventory', action='store_true', help='report preserved inputs separately without changing them')
    args = parser.parse_args()
    name = os.environ.get('GITHUB_REPOSITORY_OWNER', '').lower()
    owner = name.encode() if len(name) >= 5 else b''
    count = flagged = 0

    def check(label, stream):
        nonlocal count, flagged
        count += 1
        reason = matches(label.encode(), owner) or inspect(stream, owner)
        if reason:
            flagged += 1
            print(f'Review required for entry {count} ({Path(label).suffix[:10]}, {reason})')

    if args.tracked:
        paths = subprocess.check_output(['git', 'ls-files', '-z']).split(b'\0')
        for raw in filter(None, paths):
            file = Path(os.fsdecode(raw))
            if file.is_symlink():
                raise SystemExit('Expected regular files in checkout')
            opener = gzip.open if file.suffix == '.gz' else open
            with opener(file, 'rb') as stream:
                check(file.as_posix(), stream)
    for path in args.paths:
        if path.is_file() and path.suffix.lower() in ('.apk', '.zip'):
            with zipfile.ZipFile(path) as package:
                for entry in package.infolist():
                    if not entry.is_dir():
                        with package.open(entry) as stream:
                            check(entry.filename, stream)
        elif path.is_dir():
            for file in sorted(path.rglob('*')):
                if file.is_file():
                    opener = gzip.open if file.suffix == '.gz' else open
                    with opener(file, 'rb') as stream:
                        check(file.relative_to(path).as_posix(), stream)
        else:
            parser.error('Expected a directory, APK or ZIP')
    print(f'Inspected {count} entries, flagged {flagged}.')
    if not count or (flagged and not args.inventory):
        raise SystemExit(1)


if __name__ == '__main__':
    main()

"""Check the shipped campaign/Freeplay matrix using filenames only."""
import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
WEEKS = ROOT / 'assets/shared/weeks'


def key(name):
    return re.sub(r"""[.,'"%?!]""", '', re.sub(r'[~&;:<>#\s]', '-', name)).strip().lower()


def resolve(files, song, diff):
    suffix = '' if diff == 'normal' else '-' + diff
    candidates = [(song, song + suffix)]
    if not suffix:
        candidates.append((song, song + '-normal'))
    if diff in ('erect', 'nightmare'):
        candidates.append((song + '-erect', song + '-erect' + suffix))
    for folder, chart in candidates:
        if f'assets/shared/data/{folder}/{chart}.json' in files:
            return folder


def audit(files):
    weeks = (WEEKS / 'weekList.txt').read_text(encoding='utf-8-sig').split()
    if not weeks or len(set(weeks)) != len(weeks) or set(weeks) != {p.stem for p in WEEKS.glob('*.json')}:
        raise ValueError('Missing, duplicate or unlisted weeks')
    story = free = playable = tracks = 0
    errors = []
    folders = set()
    for name in weeks:
        data = json.loads((WEEKS / (name + '.json')).read_text(encoding='utf-8-sig'))
        diffs = [key(d.strip()) for d in (data.get('difficulties') or 'Easy,Normal,Hard').split(',')]
        common = set(diffs)
        if not data['songs'] or len(common) != len(diffs):
            errors.append(f'{name}: empty playlist or duplicate difficulties')
        for row in data['songs']:
            song = key(row[0])
            available = set()
            for diff in diffs:
                folder = resolve(files, song, diff)
                if not folder:
                    if diff not in ('erect', 'nightmare'):
                        errors.append(f'{song}: missing {diff}')
                    continue
                if f'assets/songs/{folder}/Inst.ogg' not in files:
                    errors.append(f'{folder}: missing Inst.ogg')
                available.add(diff)
                folders.add(folder)
            if not available:
                errors.append(f'{song}: no playable difficulty')
            common &= available
            if not data.get('hideFreeplay'):
                tracks += 1
                playable += len(available)
        if not data.get('hideStoryMode'):
            story += 1
            if not common:
                errors.append(f'{name}: no common difficulty')
            print(name, ', '.join(d for d in diffs if d in common))
        if not data.get('hideFreeplay'):
            free += 1
    print(f'Story weeks {story}, Freeplay weeks {free}, tracks {tracks}, chart paths {playable}')
    split = 0
    for folder in sorted(folders):
        roles = [role for role in ('Player', 'Opponent')
                 if f'assets/songs/{folder}/Voices-{role}.ogg' in files]
        if len(roles) == 2:
            split += 1
        elif roles or (folder != 'blazin' and f'assets/songs/{folder}/Voices.ogg' not in files):
            errors.append(f'{folder}: missing or incomplete vocals')
    print(f'Audio folders {len(folders)}, paired vocal tracks {split}')
    if errors:
        raise SystemExit('\n'.join(errors))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--index', type=Path, help='one repository-relative path per line')
    index = parser.parse_args().index
    audit(set(index.read_text(encoding='utf-8').splitlines()) if index else
          {p.relative_to(ROOT).as_posix() for folder in ('shared/data', 'songs')
           for p in (ROOT / 'assets' / folder).rglob('*') if p.is_file()})

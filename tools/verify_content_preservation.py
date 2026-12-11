#!/usr/bin/env python3
"""Compare supplied charts, events, characters and stage positions with source ZIP.

Only three preload typos, two event-name typos and one verified payload repair are allowed.
New files are listed separately; this is not a visual offset/animation test.
"""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import zipfile


EVENT_REPAIRS = {
    'assets/shared/data/thorns/events.json': (b'Trgger BG Ghouls', b'Trigger BG Ghouls'),
    'assets/shared/data/blammed-erect/events.json': (b'SetCameraBop', b'Set Camera Bopping'),
    'assets/shared/data/stress-(pico-mix)/events.json':
        (b'"SetHealthIcon",\r\n\t\t\t\t\t"",\r\n\t\t\t\t\t""',
         b'"SetHealthIcon",\r\n\t\t\t\t\t"1",\r\n\t\t\t\t\t"tankman-bloody"'),
}
PRELOAD_REPAIRS = {
    'assets/shared/stages/phillyStreets.json': {
        'sounds/sounds/fnf_loss_sfx-pico-gutpunch': 'sounds/fnf_loss_sfx-pico-gutpunch',
        'sounds/sounds/fnf_loss_sfx-pico': 'sounds/fnf_loss_sfx-pico',
    },
    'assets/shared/stages/schoolEvilErect.json': {
        'images/weeb/erecr/evilSchoolBG': 'images/weeb/erect/evilSchoolBG',
    },
}
BYTE_IDENTICAL_ADDITIONS = {
    'assets/shared/images/NenePixelKnifeToss.png': 'assets/shared/images/characters/nenePixel/nenePixelKnifeToss.png',
    'assets/shared/images/NenePixelKnifeToss.xml': 'assets/shared/images/characters/nenePixel/nenePixelKnifeToss.xml',
    'assets/songs/test/Inst.ogg': 'assets/songs/test/song/Inst.ogg',
    'assets/songs/test/Voices.ogg': 'assets/songs/test/song/Voices.ogg',
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def run(root, baseline):
    records, errors, additions = [], [], []
    with zipfile.ZipFile(baseline) as archive:
        for member in sorted(archive.namelist()):
            if not member.startswith('Source/assets/') or not member.endswith('.json'):
                continue
            path = member.removeprefix('Source/')
            old_bytes = archive.read(member)
            try:
                old = json.loads(old_bytes.decode('utf-8-sig'))
            except (ValueError, UnicodeError):
                continue
            song = old.get('song') if isinstance(old, dict) and isinstance(old.get('song'), dict) else old
            if re.search(r'/characters/[^/]+\.json$', path):
                kind = 'character_definition'
            elif re.search(r'/stages/[^/]+\.json$', path):
                kind = 'stage_definition'
            elif Path(path).name == 'events.json' and '/data/' in path:
                kind = 'event_track'
            elif isinstance(song, dict) and isinstance(song.get('notes'), list) and 'bpm' in song:
                kind = 'section_chart'
            else:
                continue
            current_path = root / path
            if not current_path.exists():
                errors.append({'path': path, 'reason': 'original_file_missing'})
                continue
            current_bytes = current_path.read_bytes()
            allowed_changes = []
            passed = current_bytes == old_bytes
            if path in EVENT_REPAIRS:
                before, after = EVENT_REPAIRS[path]
                repair_kind = 'event_arguments' if 'stress-(pico-mix)' in path else 'event_name'
                allowed_changes.append({'kind': repair_kind, 'from': before.decode(), 'to': after.decode(), 'occurrences': 1})
                passed = old_bytes.count(before) == 1 and current_bytes == old_bytes.replace(before, after, 1)
            elif path in PRELOAD_REPAIRS:
                expected = json.loads(old_bytes.decode('utf-8-sig'))
                preload = expected.get('preload', {})
                for before, after in PRELOAD_REPAIRS[path].items():
                    assert before in preload, (path, before)
                    preload[after] = preload.pop(before)
                    allowed_changes.append({'kind': 'preload_key', 'from': before, 'to': after})
                passed = json.loads(current_bytes.decode('utf-8-sig')) == expected
            record = {'path': path, 'kind': kind, 'preservation_check_passed': passed,
                      'byte_identical': current_bytes == old_bytes, 'approved_changes': allowed_changes,
                      'original_sha256': sha(old_bytes), 'current_sha256': sha(current_bytes)}
            records.append(record)
            if not passed:
                errors.append({'path': path, 'reason': 'unexpected_content_difference'})
        for path, source in BYTE_IDENTICAL_ADDITIONS.items():
            baseline_bytes = archive.read('Source/' + source)
            current_bytes = (root / path).read_bytes()
            passed = current_bytes == baseline_bytes == (root / source).read_bytes()
            additions.append({'path': path, 'original_source': source, 'bytes': len(current_bytes),
                              'byte_identical_to_provided_original': passed,
                              'original_sha256': sha(baseline_bytes), 'current_sha256': sha(current_bytes)})
            if not passed:
                errors.append({'path': path, 'reason': 'new_alias_does_not_match_original'})
    return {
        'status': 'passed' if not errors else 'failed',
        'baseline': str(baseline), 'baseline_member_prefix': 'Source/',
        'scope': 'All original section charts, event tracks, character JSON and stage JSON. Charts and characters must be byte-identical. Three event tracks permit one documented byte replacement each: two event-name typos and the exact SetHealthIcon arguments verified in the primary chart. Two stage JSON permit only documented preload-key corrections; every other JSON value, including authored positions, remains identical.',
        'counts': dict(Counter(x['kind'] for x in records)),
        'byte_identical_files': sum(x['byte_identical'] for x in records),
        'approved_changed_files': [x['path'] for x in records if x['approved_changes']],
        'new_byte_identical_aliases': additions, 'unexpected_changes': errors, 'files': records,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--baseline', type=Path, required=True)
    args = parser.parse_args()
    result = run(args.root.resolve(), args.baseline.resolve())
    output = args.root / 'validation/content-preservation.json'
    output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({k: v for k, v in result.items() if k != 'files'}, indent=2))
    return 0 if result['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())

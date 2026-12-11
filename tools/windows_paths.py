"""Validate Windows path identity and deduplicate byte-identical case aliases."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inspect(folder):
    files, directories = {}, {}
    for path in sorted(folder.rglob('*')):
        relative = path.relative_to(folder).as_posix()
        collection = files if path.is_file() else directories
        collection.setdefault(relative.casefold(), []).append(path)
    collisions = []
    for key, paths in files.items():
        if len(paths) > 1:
            entries = [{'path': p.relative_to(folder).as_posix(), 'bytes': p.stat().st_size, 'sha256': sha(p)} for p in paths]
            collisions.append({'windows_path': key, 'files': entries,
                               'byte_identical': len({(e['bytes'], e['sha256']) for e in entries}) == 1})
    conflicts = sorted(set(files) & set(directories))
    return {'file_collisions': collisions, 'file_directory_conflicts': conflicts}, files


def normalize(folder):
    # Preserve the supplied optional-mods note under a distinct Windows name.
    # The longer imported Codename guide keeps its existing mods/readme.txt.
    original = folder / 'mods/README.txt'
    destination = folder / 'mods/README-Optional-Mods.txt'
    expected = 'a7dd4e9ad4a714ba21fa6f0fd89cfa638a367ce8ef88cc0f9a52580f08ad98de'
    relocations = []
    if original.is_file():
        if original.stat().st_size != 48 or sha(original) != expected:
            raise RuntimeError('Unexpected contents in the narrow Windows README relocation')
        if destination.exists():
            if not destination.is_file() or destination.stat().st_size != 48 or sha(destination) != expected:
                raise RuntimeError('Windows README relocation would overwrite a different file')
            original.unlink()
        else:
            original.rename(destination)
        relocations.append({'from': 'mods/README.txt', 'to': 'mods/README-Optional-Mods.txt',
                            'bytes': 48, 'sha256': expected, 'source_files_modified': False})
    elif destination.is_file():
        if destination.stat().st_size != 48 or sha(destination) != expected:
            raise RuntimeError('The existing relocated Windows README differs')
        relocations.append({'from': 'mods/README.txt', 'to': 'mods/README-Optional-Mods.txt',
                            'bytes': 48, 'sha256': expected, 'already_applied': True, 'source_files_modified': False})
    before, _ = inspect(folder)
    if before['file_directory_conflicts'] or any(not item['byte_identical'] for item in before['file_collisions']):
        raise RuntimeError('Conflicting Windows paths: ' + json.dumps(before))
    duplicates = []
    for group in before['file_collisions']:
        keep, *aliases = group['files']
        for alias in aliases:
            (folder / alias['path']).unlink()
            duplicates.append({'removed': alias['path'], 'retained': keep['path'],
                               'bytes': alias['bytes'], 'sha256': alias['sha256']})
    after, _ = inspect(folder)
    if after['file_collisions'] or after['file_directory_conflicts']:
        raise RuntimeError('Windows paths remain ambiguous after normalization')
    report = {'status': 'passed', 'relocations': relocations,
              'byte_identical_aliases_deduplicated': duplicates, 'remaining_conflicts': after}
    (ROOT / 'validation/windows-paths.json').write_text(json.dumps(report, indent=2) + '\n')
    return report

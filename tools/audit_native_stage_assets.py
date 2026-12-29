#!/usr/bin/env python3
"""Resolve literal native-stage assets through the selected Project.xml asset map.

The reachable source graph is conservative: assets behind conditional cutscenes,
quality settings and character choices are catalogued as potential references.
This checks file availability, not animation-frame names or rendered appearance.
"""
from __future__ import annotations
import argparse
from collections import Counter
import json
from pathlib import Path
import re
from audit_serein_content import Audit, no_comments, active_haxe_source


def references(text, file):
    result = []
    for method, key in re.findall(r'''\bPaths\.(image|sound|music|video|getSparrowAtlas|getPackerAtlas|getAtlas|shaderFragment|shaderVertex)\(\s*['"]([^'"$]+)['"]\s*[,)]''', text):
        result.append((method, key))
    for key in re.findall(r'''\bnew\s+BGSprite\(\s*['"]([^'"$]+)['"]\s*[,)]''', text):
        result.append(('image', key))
    for key in re.findall(r'''\bPaths\.loadAnimateAtlas\(\s*[^,\n]+,\s*['"]([^'"$]+)['"]\s*[,)]''', text):
        result.append(('animate', key))
    for key in re.findall(r'''\bnew\s+FlxAtlasSprite\(\s*[^,\n]+,\s*[^,\n]+,\s*['"]([^'"$]+)['"]\s*[,)]''', text):
        result.append(('animate', key))
    if 'extends FlxAtlasSprite' in text:
        for key in re.findall(r'''\bsuper\(\s*[^,\n]+,\s*[^,\n]+,\s*['"]([^'"$]+)['"]\s*[,)]''', text):
            result.append(('animate', key))
    return [{'source': file, 'api': method, 'key': key} for method, key in sorted(set(result))]


def run(root: Path, platform: str):
    audit = Audit(root, platform)
    audit.project_assets()
    files = {}
    short = {}
    for path in (root / 'source').rglob('*.hx'):
        rel = path.relative_to(root).as_posix()
        cls = rel.removeprefix('source/').removesuffix('.hx').replace('/', '.')
        files[cls] = (rel, active_haxe_source(no_comments(path.read_text(errors='replace')), audit.defines))
        short.setdefault(path.stem, []).append(cls)

    def deps(cls):
        _, text = files[cls]
        explicit = {full.split('.')[-1]: full for full in re.findall(r'\bimport\s+([\w.]+)\s*;', text)}
        types = set(re.findall(r'\b(?:new|extends)\s+([\w.]+)', text))
        types.update(re.findall(r'\b([A-Z]\w*)\.', text))
        found = set()
        for typ in types:
            if typ in files:
                found.add(typ)
            elif typ in explicit and explicit[typ] in files:
                found.add(explicit[typ])
            else:
                choices = short.get(typ, [])
                local = cls.rsplit('.', 1)[0] + '.' + typ
                if local in choices:
                    found.add(local)
                elif len(choices) == 1:
                    found.add(choices[0])
        return {x for x in found if x.startswith('states.stages.')}

    result, missing = [], []
    for stage, cls in sorted(audit.implementations.items()):
        if '.' not in cls:
            cls = 'states.stages.' + cls
        if not cls.startswith('states.stages.'):
            continue
        stage_path = audit.resolve('stages/' + stage + '.json')
        if not stage_path:
            # A script-only mod may supply its own definition at runtime.
            continue
        if cls not in files:
            missing.append({'stage': stage, 'source': cls, 'missing_path': cls.replace('.', '/') + '.hx'})
            continue
        stage_data = json.loads((root / stage_path).read_text(encoding='utf-8-sig'))
        level = stage_data.get('directory')
        pending, visited = [cls], set()
        bindings = []
        while pending:
            current = pending.pop()
            if current in visited or current not in files: continue
            visited.add(current)
            pending.extend(deps(current) - visited)
            rel, text = files[current]
            for ref in references(text, rel):
                method, key = ref['api'], ref['key']
                paths = []
                if method in ['image', 'getSparrowAtlas', 'getPackerAtlas', 'getAtlas']:
                    paths.append('images/' + key + '.png')
                    if method == 'getSparrowAtlas': paths.append('images/' + key + '.xml')
                    elif method == 'getPackerAtlas': paths.append('images/' + key + '.txt')
                elif method == 'animate':
                    paths.append('images/' + key + '/Animation.json')
                elif method in ['sound', 'music']: paths.append(method + ('s' if method == 'sound' else '') + '/' + key + '.ogg')
                elif method == 'video': paths.append('videos/' + key + '.mp4')
                elif method in ['shaderFragment', 'shaderVertex']:
                    paths.append('shaders/' + key + ('.frag' if method == 'shaderFragment' else '.vert'))
                resolved = {path: audit.resolve(path, level) for path in paths}
                binding = {**ref, 'paths': resolved}
                bindings.append(binding)
                for path, selected in resolved.items():
                    if selected is None:
                        missing.append({'stage': stage, 'level': level, **ref, 'missing_path': path,
                                        'conditional_reference': True})
        result.append({'stage': stage, 'native_class': cls, 'stage_definition': stage_path, 'level': level,
                       'reachable_source_files': [files[x][0] for x in sorted(visited)], 'references': bindings})
    return {'platform': platform, 'stage_count': len(result), 'literal_bindings': sum(len(x['references']) for x in result),
            'unresolved_count': len(missing), 'unresolved_by_source': dict(Counter(x['source'] for x in missing)),
            'scope': __doc__, 'stages': result, 'unresolved': missing}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--platform', choices=['android', 'windows'], default='android')
    args = parser.parse_args()
    data = run(args.root.resolve(), args.platform)
    dest = args.root / 'validation/native-stage-asset-bindings.json'
    dest.write_text(json.dumps(data, indent=2) + '\n')
    print(json.dumps({k: v for k, v in data.items() if k not in ['stages', 'scope']}, indent=2))
    raise SystemExit(1 if data['unresolved_count'] else 0)

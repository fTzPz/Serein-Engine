#!/usr/bin/env python3
"""Inventory Serein assets and validate references without executing game scripts.

Uses Project.xml's first-declaration asset priority, Paths.formatToSongPath and
PSliceSongPaths' Erect/Nightmare rules. Reports physical and selected runtime
files separately. This is not a gameplay, GPU, script-execution or visual test.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
from functools import lru_cache
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import xml.etree.ElementTree as ET


def song_path(value):
    # source/backend/Paths.hx: formatToSongPath. Do not replace this with slugify.
    return re.sub(r'''[.,'"%?!]''', '', re.sub(r'[~&;:<>#\s]', '-', value)).strip().lower()


def number(value):
    return isinstance(value, (float, int)) and not isinstance(value, bool) and math.isfinite(value)


def event_commands(row):
    """Mirror ChartEvents.normalize, including extra blocks and opaque row data."""
    if not isinstance(row, list) or len(row) < 2 or not number(row[0]) or not isinstance(row[1], list):
        raise ValueError('Event must contain a finite timestamp and an event list.')
    commands = list(row[1])
    for block in row[2:]:
        if isinstance(block, list) and block and isinstance(block[0], list):
            commands.extend(block)
    if not commands:
        raise ValueError('Empty event group.')
    if any(not isinstance(cmd, list) or not cmd or not isinstance(cmd[0], str) for cmd in commands):
        raise ValueError('Event name is missing or not a string.')
    return commands


def vector(value, size=2):
    return isinstance(value, list) and len(value) >= size and all(number(x) for x in value[:size])


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def no_comments(text):
    # Keep quoted strings intact. Useful for source reference extraction only.
    return re.sub(r'''("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|//[^\n]*|/\*[\s\S]*?\*/''',
                  lambda m: m.group(1) or ('\n' * m.group(0).count('\n')), text)


def haxe_defines(root, platform):
    result = {'sys', 'cpp', 'native', 'officialBuild', 'BASE_GAME_FILES', 'MODS_ALLOWED',
              'LUA_ALLOWED', 'HSCRIPT_ALLOWED', 'VIDEOS_ALLOWED', 'flxanimate', 'funkin.vis', platform}
    result.update({'mobile'} if platform == 'android' else {'desktop'})
    # A clean source checkout has no generated HXML yet. Resolve the project's
    # active feature defines as well, or supported optional stages become false
    # missing-renderer errors before the first compilation.
    def condition(value):
        return any(all(word in result for word in part.strip().split())
                   for part in value.split('||'))

    def visit(element):
        if element.get('if') and not condition(element.get('if')):
            return
        if element.get('unless') and condition(element.get('unless')):
            return
        if element.tag in ('define', 'haxedef') and element.get('name'):
            result.add(element.get('name'))
        for child in element:
            visit(child)

    visit(ET.parse(root / 'Project.xml').getroot())
    hxml = root / ('export/release/' + platform + '/haxe/release.hxml')
    if hxml.exists():
        result.update(re.findall(r'^-D\s+([^=\s]+)', hxml.read_text(), re.M))
    return result


def active_haxe_source(text, defines):
    """Filter Boolean Haxe conditional branches (including inline #if/#end).

    Used for literal-reference inspection, not as a replacement Haxe parser.
    Complex version comparisons are kept conservatively; these do not occur in
    the port's platform/LEGACY_PSYCH branches.
    """
    def expression(start):
        tokens = list(re.finditer(r'\s*(!|&&|\|\||\(|\)|[A-Za-z_][\w.]*)', text[start:]))
        index, end = 0, start

        def primary():
            nonlocal index, end
            if index >= len(tokens): raise ValueError('missing condition')
            token = tokens[index].group(1)
            if tokens[index].start() > (tokens[index - 1].end() if index else 0): raise ValueError('complex condition')
            index += 1
            end = start + tokens[index - 1].end()
            if token == '!': return not primary()
            if token == '(':
                value = boolean_or()
                if index >= len(tokens) or tokens[index].group(1) != ')': raise ValueError('unclosed condition')
                end = start + tokens[index].end()
                index += 1
                return value
            if token in [')', '&&', '||']: raise ValueError('unexpected operator')
            return token in defines

        def boolean_and():
            nonlocal index, end
            value = primary()
            while index < len(tokens) and tokens[index].group(1) == '&&':
                index += 1
                right = primary()
                value = value and right
            return value

        def boolean_or():
            nonlocal index, end
            value = boolean_and()
            while index < len(tokens) and tokens[index].group(1) == '||':
                index += 1
                right = boolean_and()
                value = value or right
            return value
        try:
            # Haxe compound guards are parenthesized. With a bare define in
            # 'paused #if android || button #end', the || belongs to the game.
            return primary(), end
        except ValueError:
            stop = text.find('\n', start)
            return True, len(text) if stop < 0 else stop

    output, stack, cursor, active = [], [], 0, True
    for match in re.finditer(r'#(if|elseif|else|end)\b', text):
        if match.start() < cursor: continue
        if active: output.append(text[cursor:match.start()])
        keyword = match.group(1)
        cursor = match.end()
        if keyword in ['if', 'elseif']:
            enabled, cursor = expression(cursor)
            if keyword == 'if':
                stack.append([active, enabled])
                active = active and enabled
            elif stack:
                parent, taken = stack[-1]
                active = parent and not taken and enabled
                stack[-1][1] = taken or enabled
        elif keyword == 'else' and stack:
            parent, taken = stack[-1]
            active = parent and not taken
            stack[-1][1] = True
        elif keyword == 'end' and stack:
            active = stack.pop()[0]
    if active: output.append(text[cursor:])
    return ''.join(output)


def block_after(text, pattern):
    match = re.search(pattern, text)
    if not match:
        return ''
    start = text.find('{', match.end())
    if start < 0:
        return ''
    quote = None
    escaped = False
    depth = 0
    for pos in range(start, len(text)):
        char = text[pos]
        if quote:
            if escaped:
                escaped = False
            elif char == '\\':
                escaped = True
            elif char == quote:
                quote = None
        elif char in "\"'":
            quote = char
        elif char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[start + 1:pos]
    return ''


def stage_implementations(text):
    """The native pack and bundled renderer dispatch on curStage separately."""
    source = no_comments(text)
    switches = list(re.finditer(r'\bswitch\s*\(curStage\)\s*\{', source))
    result = {}
    for switch in switches:
        body = block_after(source[switch.start():], r'\bswitch\s*\(curStage\)')
        entries = re.split(r'\bcase\s+', body)[1:]
        for entry in entries:
            labels, sep, branch = entry.partition(':')
            ctor = re.search(r'\bnew\s+([\w.]+)\s*\(', branch)
            if not sep or not ctor:
                continue
            for label in re.findall(r"""['"]([^'"]+)['"]""", labels):
                # The later bundled dispatch owns the normal Psych chart assets.
                result[label] = ctor[1]
    return result


def switch_string_cases(text, expression):
    body = block_after(no_comments(text), r'\bswitch\s*\(\s*' + expression + r'\s*\)')
    # Remove nested brace blocks while retaining the outer switch labels.
    quote = None
    escaped = False
    depth = 0
    outer = []
    for char in body:
        if quote:
            if depth == 0:
                outer.append(char)
            if escaped:
                escaped = False
            elif char == '\\':
                escaped = True
            elif char == quote:
                quote = None
        elif char in "\"'":
            quote = char
            if depth == 0:
                outer.append(char)
        elif char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
        elif depth == 0:
            outer.append(char)
    result = []
    for case in re.findall(r'\bcase\s+([^:]+):', ''.join(outer)):
        result.extend(re.findall(r'''["']([^"']+)["']''', case))
    return result


def all_switch_string_cases(text, expression):
    clean = no_comments(text)
    result = []
    for match in re.finditer(r'\bswitch\s*\(\s*' + expression + r'\s*\)', clean):
        result.extend(switch_string_cases(clean[match.start():], expression))
    return sorted(set(result))


class Audit:
    def __init__(self, root, platform):
        self.root = root
        self.platform = platform
        self.findings = []
        self.jsons = {}
        self.runtime = {}
        self.candidates = defaultdict(list)
        self.catalog = {'charts': [], 'weeks': [], 'characters': [], 'stages': [],
                        'scripts': [], 'shaders': [], 'event_handlers': {}, 'duplicate_destinations': []}
        self.source = {}
        self.defines = haxe_defines(root, platform)
        for name in ['Paths', 'PSliceSongPaths', 'StageData', 'AssetResolver', 'Difficulty']:
            path = root / 'source/backend' / (name + '.hx')
            self.source[name] = path.read_text(encoding='utf-8') if path.exists() else ''
        self.playstate = (root / 'source/states/PlayState.hx').read_text(encoding='utf-8')
        self.implementations = stage_implementations(active_haxe_source(self.playstate, self.defines))
        self.event_handlers = defaultdict(list)
        self.stage_handlers = defaultdict(set)
        self.conditional_handlers = {}
        self.global_event_handlers = defaultdict(list)
        self.event_sources = {}
        self.note_type_sources = defaultdict(list)
        self._seen_findings = set()

    def finding(self, severity, code, path, message, **details):
        record = {'severity': severity, 'code': code, 'path': path, 'message': message, **details}
        key = json.dumps(record, sort_keys=True)
        if key not in self._seen_findings:
            self._seen_findings.add(key)
            self.findings.append(record)

    def project_assets(self):
        defines = {'officialBuild', 'release', 'sys', 'cpp', self.platform}
        defines.update({'mobile'} if self.platform == 'android' else {'desktop', 'windows'})

        def condition(value):
            return any(all(word in defines for word in part.strip().split()) for part in value.split('||'))

        def visit(node):
            if node.get('if') and not condition(node.get('if')):
                return
            if node.get('unless') and condition(node.get('unless')):
                return
            if node.tag in ('define', 'haxedef'):
                defines.add(node.get('name'))
            if node.tag == 'assets':
                source = node.get('path', '')
                if source.startswith('assets/'):
                    source_path = self.root / source
                    files = sorted(source_path.rglob('*')) if source_path.is_dir() else [source_path]
                    for physical in files:
                        if not physical.is_file():
                            continue
                        suffix = physical.relative_to(source_path).as_posix() if source_path.is_dir() else ''
                        excludes = node.get('exclude', '').split('|')
                        if any(x and (physical.match(x) or Path(suffix).match(x)) for x in excludes):
                            continue
                        dest = node.get('rename', source).rstrip('/') + ('/' + suffix if suffix else '')
                        self.candidates[dest].append(physical.relative_to(self.root).as_posix())
                        self.runtime.setdefault(dest, physical.relative_to(self.root).as_posix())
            for child in node:
                visit(child)

        visit(ET.parse(self.root / 'Project.xml').getroot())
        for dest, sources in sorted(self.candidates.items()):
            if len(sources) < 2:
                continue
            hashes = {p: digest(self.root / p) for p in sources}
            if len(set(hashes.values())) > 1:
                self.catalog['duplicate_destinations'].append({'runtime_path': dest, 'selected': sources[0], 'sources': hashes})

    def parse_json(self):
        for folder in ['assets', 'mods', 'codename_mods']:
            for path in sorted((self.root / folder).rglob('*.json')):
                rel = path.relative_to(self.root).as_posix()
                duplicates = []

                def pairs(items):
                    result = {}
                    for key, value in items:
                        if key in result:
                            duplicates.append(key)
                        result[key] = value
                    return result

                try:
                    data = json.loads(path.read_text(encoding='utf-8-sig'), object_pairs_hook=pairs,
                                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError('Non-finite number: ' + value)))
                    self.jsons[rel] = data
                    if duplicates:
                        self.finding('warning', 'duplicate_json_keys', rel, 'Last key wins; review authored intent.', keys=duplicates)
                except (ValueError, UnicodeError) as error:
                    self.finding('error', 'invalid_json', rel, str(error))

    def resolve(self, key, level=None, folder=None):
        if folder:
            keys = ['assets/' + folder + '/' + key]
        else:
            keys = (['assets/' + level + '/' + key] if level and level != 'shared' else [])
            keys += ['assets/shared/' + key]
        return next((self.runtime[k] for k in keys if k in self.runtime), None)

    def stage_for(self, slug):
        name = slug.removesuffix('-nightmare')
        erect = name.endswith('-erect')
        if erect:
            name = name[:-6]
        body = block_after(no_comments(self.source['StageData']), r'function\s+vanillaSongStage\s*\(')
        erect_body = block_after(body, r'if\s*\(erect\)\s*switch\s*\(song\)')
        for candidate in ([erect_body] if erect else []) + [body.replace(erect_body, '')]:
            for cases, stage in re.findall(r'''case\s+([^:]+):\s*return\s+['"]([^'"]+)['"]''', candidate):
                if name in re.findall(r'''['"]([^'"]+)['"]''', cases):
                    return stage
        return 'stage'

    def chart_path(self, song, difficulty):
        folder = song_path(song)
        suffix = '' if difficulty.lower() == 'normal' else '-' + song_path(difficulty)
        chart = folder + suffix
        direct = self.resolve('data/' + folder + '/' + chart + '.json')
        if direct:
            return direct
        if difficulty.lower() in ('erect', 'nightmare'):
            remix = folder if folder.endswith('-erect') else folder + '-erect'
            found = self.resolve('data/' + remix + '/' + remix + suffix + '.json')
            if found:
                return found
        if not suffix:
            return self.resolve('data/' + folder + '/' + chart + '-normal.json')
        return None

    def handlers(self):
        for name in all_switch_string_cases(active_haxe_source(self.playstate, self.defines), 'eventName'):
            self.event_handlers[name].append('source/states/PlayState.hx')
            self.global_event_handlers[name].append('source/states/PlayState.hx')
        for path in sorted((self.root / 'source/states/stages').rglob('*.hx')):
            text = active_haxe_source(path.read_text(encoding='utf-8'), self.defines)
            native_names = all_switch_string_cases(text, 'eventName')
            native_names += re.findall(r'''\beventName\s*==\s*['"]([^'"]+)['"]''', no_comments(text))
            if path.stem == "CampaignLighting" and "new states.stages.CampaignLighting(curStage)" in self.playstate:
                # Only the alternate tank class consumes these conditional masks.
                condition = re.search(r"""tankStage\s*=\s*stageId\s*==\s*['"]([^'"]+)['"]""", text)
                for token, event in re.findall(r"""final\s+(\w+)\s*=\s*['"]([^'"]+)['"]\.toLowerCase\(""", text):
                    if condition and re.search(r"action\s*[!=]=\s*" + re.escape(token) + r"\b", text):
                        self.conditional_handlers[(condition[1], event)] = path.relative_to(self.root).as_posix()
            for name in set(native_names):
                source = path.relative_to(self.root).as_posix()
                self.event_handlers[name].append(source)
                self.stage_handlers[path.stem].add(name)
                fqcn = source.removeprefix('source/').removesuffix('.hx').replace('/', '.')
                if path.stem == 'VSliceEvents' and re.search(r'\bnew\s+' + re.escape(fqcn) + r'\s*\(', self.playstate):
                    self.global_event_handlers[name].append(source)
        for dest, src in self.runtime.items():
            if Path(src).suffix not in ('.lua', '.hx'):
                continue
            text = no_comments((self.root / src).read_text(errors='replace'))
            if 'onEvent' not in text:
                continue
            names = set(re.findall(r'''\b(?:name|eventName|event)\s*==\s*['"]([^'"]+)['"]''', text))
            names.update(switch_string_cases(text, '(?:name|eventName|event)'))
            self.event_sources[src] = names
            if re.match(r'assets/shared/scripts/[^/]+\.(lua|hx)$', dest):
                for name in names:
                    self.event_handlers[name].append(src)
                    self.global_event_handlers[name].append(src)
        native_graph = self.root / 'validation/native-stage-asset-bindings.json'
        self.native_stage_sources = {}
        if native_graph.exists():
            for stage in json.loads(native_graph.read_text()).get('stages', []):
                self.native_stage_sources[stage['stage']] = stage['reachable_source_files']
        # The standard Blazin stage delegates note behavior to two instantiated
        # handler classes. Follow those real constructors/inheritance as well,
        # instead of either accepting every stage's handler globally or marking
        # delegated behavior as absent.
        stage_files = {}
        short_names = defaultdict(list)
        for path in (self.root / 'source/states/stages').rglob('*.hx'):
            source = path.relative_to(self.root).as_posix()
            fqcn = source.removeprefix('source/').removesuffix('.hx').replace('/', '.')
            stage_files[fqcn] = (source, active_haxe_source(no_comments(path.read_text()), self.defines))
            short_names[path.stem].append(fqcn)
        for stage, implementation in self.implementations.items():
            if stage in self.native_stage_sources:
                continue
            cls = implementation if '.' in implementation else 'states.stages.' + implementation
            pending, visited = [cls], set()
            while pending:
                current = pending.pop()
                if current in visited or current not in stage_files:
                    continue
                visited.add(current)
                _, text = stage_files[current]
                imports = {name.split('.')[-1]: name for name in re.findall(r'\bimport\s+([\w.]+)\s*;', text)}
                for name in re.findall(r'\b(?:new|extends)\s+([\w.]+)', text):
                    target = name if name in stage_files else imports.get(name)
                    if target not in stage_files:
                        options = short_names.get(name, [])
                        target = options[0] if len(options) == 1 else None
                    if target in stage_files:
                        pending.append(target)
            self.native_stage_sources[stage] = [stage_files[name][0] for name in sorted(visited)]
        note_files = [self.root / 'source/objects/Note.hx', self.root / 'source/states/PlayState.hx']
        self.global_note_sources = {'source/objects/Note.hx', 'source/states/PlayState.hx'}
        if 'backend.PSliceNoteAnimations.tryCheer' in self.playstate:
            note_files.append(self.root / 'source/backend/PSliceNoteAnimations.hx')
            self.global_note_sources.add('source/backend/PSliceNoteAnimations.hx')
        note_files += list((self.root / 'source/states/stages').rglob('*.hx'))
        for path in note_files:
            source = path.relative_to(self.root).as_posix()
            text = active_haxe_source(no_comments(path.read_text()), self.defines)
            names = all_switch_string_cases(text, r'(?:note\.)?noteType')
            names += re.findall(r'''\b(?:note\.)?noteType\s*==\s*['"]([^'"]+)['"]''', text)
            if path.name == 'Note.hx':
                setter = block_after(text, r'function\s+set_noteType\s*\(')
                names += all_switch_string_cases(setter, 'value')
            for name in set(names):
                self.note_type_sources[name].append(source)
        self.catalog['event_handlers'] = dict(sorted(self.event_handlers.items()))
        self.catalog['note_type_handlers'] = dict(sorted(self.note_type_sources.items()))

    @lru_cache(maxsize=None)
    def active_event_sources(self, event, stage, folder, level):
        sources = list(self.global_event_handlers.get(event, []))
        conditional = self.conditional_handlers.get((stage, event))
        if conditional:
            sources.append(conditional)
        implementation = self.implementations.get(stage)
        native_sources = self.native_stage_sources.get(stage, [])
        if implementation and not native_sources:
            cls = implementation if '.' in implementation else 'states.stages.' + implementation
            native_sources = ['source/' + cls.replace('.', '/') + '.hx']
        for source in native_sources:
            if event in self.stage_handlers.get(Path(source).stem, set()):
                sources.append(source)
        for ext in ['.lua', '.hx']:
            custom = self.resolve('custom_events/' + event + ext)
            if custom:
                sources.append(custom)
            stage_script = self.resolve('stages/' + stage + ext, level)
            if stage_script and event in self.event_sources.get(stage_script, set()):
                sources.append(stage_script)
        for dest, source in self.runtime.items():
            if dest.startswith('assets/shared/data/' + folder + '/') and dest.count('/') == 4:
                if event in self.event_sources.get(source, set()):
                    sources.append(source)
        return sorted(set(sources))

    def references(self):
        selected_json = [(dest, src, self.jsons[src]) for dest, src in sorted(self.runtime.items()) if src in self.jsons]
        for dest, src, raw in selected_json:
            if re.match(r'assets/[^/]+/stages/[^/]+\.json$', dest) and isinstance(raw, dict):
                stage = Path(dest).stem
                level = raw.get('directory')
                scripts = [self.resolve('stages/' + stage + ext) for ext in ['.hx', '.lua']]
                implementation = self.implementations.get(stage)
                scene_3d = self.resolve('stages3d/' + stage + '.json') if 'SEREIN_3D' in self.defines and re.search(r'load3DScene\s*\(\s*curStage\s*\)', self.playstate) else None
                self.catalog['stages'].append({'id': stage, 'path': src, 'runtime_path': dest, 'directory': level,
                                               'native_class': implementation, 'scripts': [x for x in scripts if x], 'scene_3d': scene_3d, 'data': raw})
                if not implementation and not any(scripts) and not raw.get('objects') and not scene_3d:
                    self.finding('error', 'stage_has_no_renderer', src, 'Stage has authored positions but no registered class, stage script or objects.', stage=stage)
                if scene_3d:
                    definition = self.jsons.get(scene_3d, {})
                    for obj in definition.get('objects', []):
                        if obj.get('type') == 'model' and obj.get('path') and not self.resolve(obj['path'], level):
                            self.finding('error', 'missing_3d_model', scene_3d, 'Registered 3D scene references an absent model.', model=obj['path'])
                for field in ['boyfriend', 'girlfriend', 'opponent']:
                    if not vector(raw.get(field)):
                        self.finding('error', 'invalid_stage_position', src, 'Expected two finite position components.', field=field)
                for field in ['camera_boyfriend', 'camera_girlfriend', 'camera_opponent']:
                    if raw.get(field) is not None and not vector(raw[field]):
                        self.finding('error', 'invalid_camera_offset', src, 'Expected two finite camera-offset components.', field=field)
                for key in raw.get('preload', {}):
                    if not isinstance(key, str):
                        continue
                    if key.endswith('/'):
                        prefixes = ['assets/' + str(level) + '/' + key, 'assets/shared/' + key]
                        found = any(any(p.startswith(pre) for pre in prefixes) for p in self.runtime)
                    else:
                        ext = '.png' if key.startswith('images/') else '.ogg' if key.startswith(('sounds/', 'music/')) else ''
                        found = self.resolve(key + ext, level)
                    if not found:
                        self.finding('warning', 'unresolved_stage_preload', src, 'Declared preload target is absent from selected assets.', reference=key, directory=level)
            if re.match(r'assets/[^/]+/characters/[^/]+\.json$', dest) and isinstance(raw, dict):
                image = raw.get('image') or raw.get('assetPath', '').removeprefix('shared:')
                entry = {'id': Path(dest).stem, 'path': src, 'runtime_path': dest, 'image': image,
                         'position': raw.get('position', raw.get('offsets')), 'camera_position': raw.get('camera_position', raw.get('cameraOffsets')),
                         'animations': raw.get('animations', []), 'healthicon': raw.get('healthicon'), 'vocals_file': raw.get('vocals_file')}
                self.catalog['characters'].append(entry)
                for field in ['position', 'camera_position']:
                    if entry[field] is not None and not vector(entry[field]):
                        self.finding('error', 'invalid_character_offset', src, 'Expected two finite offset components.', field=field)
                for animation in raw.get('animations', []):
                    if not isinstance(animation, dict):
                        self.finding('error', 'invalid_animation_entry', src, 'Animation entry is not an object.')
                    elif animation.get('offsets') is not None and not vector(animation['offsets']):
                        self.finding('error', 'invalid_animation_offset', src, 'Expected two finite animation-offset components.', animation=animation.get('anim', animation.get('name')))
            song = raw.get('song') if isinstance(raw, dict) and isinstance(raw.get('song'), dict) else raw
            if isinstance(song, dict) and isinstance(song.get('notes'), list) and 'bpm' in song and '/data/' in dest:
                self.chart(dest, src, song)
            if re.match(r'assets/[^/]+/weeks/[^/]+\.json$', dest) and isinstance(raw, dict):
                self.week(dest, src, raw)

    def chart(self, dest, src, song):
        folder = Path(dest).parent.name
        slug = song_path(str(song.get('song', folder)))
        stage = song.get('stage') or self.stage_for(folder)
        stage_path = self.resolve('stages/' + stage + '.json')
        stage_data = self.jsons.get(stage_path, {})
        level = stage_data.get('directory') if isinstance(stage_data, dict) else None
        names = {'player1': song.get('player1') or 'bf', 'player2': song.get('player2') or 'dad', 'gfVersion': song.get('gfVersion') or song.get('player3')}
        event_counts = Counter()
        note_types = Counter()
        note_count = 0
        note_issues = Counter()
        events = []
        auxiliary = 'picospeaker' in Path(src).stem
        for field in ['bpm', 'speed']:
            if not number(song.get(field)) or song[field] <= 0:
                self.finding('error', 'invalid_chart_' + field, src, 'Expected a finite positive number.', value=song.get(field))
        if song.get('offset') is not None and not number(song['offset']):
            self.finding('error', 'invalid_song_offset', src, 'Song offset is not finite.', value=song['offset'])
        for index, section in enumerate(song['notes']):
            if not isinstance(section, dict) or not isinstance(section.get('sectionNotes'), list):
                note_issues['invalid_section'] += 1
                continue
            if section.get('changeBPM') and (not number(section.get('bpm')) or section['bpm'] <= 0):
                note_issues['invalid_section_bpm'] += 1
            for note in section['sectionNotes']:
                if not isinstance(note, list) or len(note) < 3:
                    note_issues['malformed_note'] += 1
                    continue
                if number(note[1]) and note[1] < 0:
                    events.append([note[0], [note[2:5]]])
                    continue
                note_count += 1
                if not number(note[0]):
                    note_issues['invalid_note_time'] += 1
                if not number(note[1]) or int(note[1]) != note[1] or not 0 <= note[1] <= 11:
                    note_issues['invalid_note_lane'] += 1
                if not number(note[2]) or note[2] < 0:
                    note_issues['invalid_sustain_length'] += 1
                if len(note) > 3 and isinstance(note[3], str) and note[3]:
                    note_types[note[3]] += 1
        if note_issues:
            self.finding('error', 'invalid_note_data', src, 'Malformed note or section data.', counts=dict(note_issues))
        if isinstance(song.get('events'), list):
            events.extend(song['events'])
        external_event_path = self.resolve('data/' + slug + '/events.json', level)
        external = self.jsons.get(external_event_path, {})
        if isinstance(external, dict) and isinstance(external.get('song'), dict):
            external = external['song']
        if not auxiliary and isinstance(external, dict) and isinstance(external.get('events'), list):
            events.extend(external['events'])
        event_bindings = {}
        for event in events:
            try:
                commands = event_commands(event)
            except ValueError as exc:
                self.finding('error', 'invalid_event_data', src, str(exc))
                continue
            for sub in commands:
                name = sub[0]
                event_counts[name] += 1
                sources = self.active_event_sources(name, stage, folder, level)
                event_bindings[name] = {'sources': sources, 'status': 'registered' if sources else 'empty_marker' if name == '' else 'unresolved'}
                if name and not sources:
                    self.finding('warning', 'unresolved_event_handler', src, 'No registered handler for this stage or exact custom-event file; dynamic script handlers need runtime review.', event=name, event_file=external_event_path)
                if name == 'Change Character' and len(sub) >= 3 and isinstance(sub[2], str) and sub[2]:
                    if not self.resolve('characters/' + sub[2] + '.json', level):
                        self.finding('error', 'missing_event_character', src, 'Change Character references a missing character.', character=sub[2])
                if name == 'SetHealthIcon':
                    if len(sub) < 3 or not isinstance(sub[1], str) or sub[1].strip() not in ['0', '1'] or not isinstance(sub[2], str) or not sub[2].strip():
                        self.finding('error', 'invalid_health_icon_event', src, 'Supported SetHealthIcon requires explicit char 0/1 and a nonempty icon ID.', event_file=external_event_path)
                    elif not (self.resolve('images/icons/' + sub[2].strip() + '.png', level) or self.resolve('images/icons/icon-' + sub[2].strip() + '.png', level)):
                        self.finding('error', 'missing_event_health_icon', src, 'SetHealthIcon icon image is absent; the runtime fallback would hide missing original content.', icon=sub[2], event_file=external_event_path)
        refs = {}
        for role, name in names.items():
            if not name:
                continue  # Native stage may choose its own GF default.
            found = self.resolve('characters/' + name + '.json', level)
            refs[role] = found
            if not found:
                self.finding('error', 'missing_chart_character', src, 'Chart references a missing character definition.', role=role, character=name)
            else:
                char = self.jsons.get(found, {})
                image = char.get('image') or char.get('assetPath', '').removeprefix('shared:')
                for key in image.split(','):
                    key = key.strip()
                    if not self.resolve('images/' + key + '.png', level) and not self.resolve('images/' + key + '/Animation.json', level):
                        self.finding('error', 'missing_character_image', src, 'Character atlas/image is unavailable in this stage context.', character=name, definition=found, image=key, directory=level)
        if not stage_path:
            self.finding('error', 'missing_chart_stage', src, 'Chart references a missing stage JSON.', stage=stage)
        audio = {'instrumental': self.resolve(slug + '/Inst.ogg', folder='songs')}
        if not audio['instrumental']:
            self.finding('error', 'missing_instrumental', src, 'Chart audio name has no instrumental.', audio_song=slug)
        if song.get('needsVoices'):
            player = self.jsons.get(refs.get('player1'), {})
            opponent = self.jsons.get(refs.get('player2'), {})
            audio['player'] = self.resolve(slug + '/Voices-' + (player.get('vocals_file') or 'Player') + '.ogg', folder='songs') or self.resolve(slug + '/Voices.ogg', folder='songs')
            audio['opponent'] = self.resolve(slug + '/Voices-' + (opponent.get('vocals_file') or 'Opponent') + '.ogg', folder='songs')
            if not audio['player']:
                self.finding('warning', 'missing_player_vocals', src, 'needsVoices is true but the selected Player/fallback stem is absent.', audio_song=slug)
        note_type_bindings = {}
        implementation = self.implementations.get(stage)
        native_sources = set(self.native_stage_sources.get(stage, []))
        if implementation:
            cls = implementation if '.' in implementation else 'states.stages.' + implementation
            native_sources.add('source/' + cls.replace('.', '/') + '.hx')
        for name in note_types:
            handlers = [source for source in self.note_type_sources.get(name, [])
                        if source in self.global_note_sources or source in native_sources]
            for ext in ['.lua', '.hx']:
                custom = self.resolve('custom_notetypes/' + name + ext)
                if custom:
                    handlers.append(custom)
            note_type_bindings[name] = {'sources': sorted(set(handlers)), 'status': 'implementation_found' if handlers else 'unresolved'}
            if not handlers:
                self.finding('warning', 'unresolved_note_type', src, 'No literal native note-type behavior or custom-note file found; dynamic scripts require runtime review.', note_type=name, count=note_types[name])
        self.catalog['charts'].append({'path': src, 'runtime_path': dest, 'folder': folder, 'audio_song': slug,
            'format': song.get('format', 'legacy'), 'bpm': song.get('bpm'), 'speed': song.get('speed'), 'offset': song.get('offset', 0),
            'sections': len(song['notes']), 'notes': note_count, 'stage': stage, 'stage_definition': stage_path,
            'characters': names, 'character_definitions': refs, 'audio': audio,
            'events': dict(event_counts), 'event_bindings': event_bindings, 'external_events': external_event_path,
            'note_types': dict(note_types), 'note_type_bindings': note_type_bindings, 'auxiliary_animation_chart': auxiliary})

    def week(self, dest, src, data):
        difficulties = [s.strip() for s in data.get('difficulties', '').split(',') if s.strip()] if isinstance(data.get('difficulties'), str) else []
        difficulties = difficulties or ['Easy', 'Normal', 'Hard']
        songs = []
        for item in data.get('songs', []):
            name = item[0] if isinstance(item, list) and item else item if isinstance(item, str) else None
            if not isinstance(name, str) or not name.strip():
                self.finding('error', 'invalid_week_song', src, 'Week song row has no valid name.')
                continue
            charts = {diff: self.chart_path(name, diff) for diff in difficulties}
            if not any(charts.values()):
                self.finding('error', 'week_song_has_no_chart', src, 'No declared difficulty resolves for the week song.', song=name, difficulties=difficulties)
            songs.append({'name': name, 'normalized': song_path(name), 'charts': charts})
        story_difficulties = [d for d in difficulties if songs and all(s['charts'][d] for s in songs)]
        if songs and not story_difficulties and not data.get('hideStoryMode'):
            self.finding('error', 'week_has_no_complete_difficulty', src, 'No declared Story difficulty exists for every song.')
        self.catalog['weeks'].append({'path': src, 'runtime_path': dest, 'id': Path(dest).stem,
            'declared_difficulties': difficulties, 'available_story_difficulties': story_difficulties,
            'hideStoryMode': data.get('hideStoryMode', False), 'hideFreeplay': data.get('hideFreeplay', False), 'songs': songs})

    def scripts_shaders(self):
        shader_pairs = defaultdict(dict)
        for dest, src in sorted(self.runtime.items()):
            if Path(dest).suffix in ('.frag', '.vert', '.glsl'):
                shader_pairs[str(Path(dest).with_suffix(''))][Path(dest).suffix[1:]] = src
        for key, pair in shader_pairs.items():
            self.catalog['shaders'].append({'runtime_stem': key, 'files': pair, 'gpu_compilation': 'not_run'})
            for src in pair.values():
                if not (self.root / src).read_text().strip():
                    self.finding('error', 'empty_shader_source', src, 'Shader source is empty.')
        for folder in ['assets', 'mods', 'codename_mods']:
            for path in sorted((self.root / folder).rglob('*')):
                if not path.is_file() or path.suffix.lower() not in ('.hx', '.lua', '.hscript', '.hxs', '.hxc'):
                    continue
                src = path.relative_to(self.root).as_posix()
                text = no_comments(path.read_text(encoding='utf-8-sig'))
                references = []
                for method, key in re.findall(r'''\bPaths\.(image|sound|music|video|getSparrowAtlas|getAtlas)\(\s*['"]([^'"$]+)['"]\s*[,)]''', text):
                    references.append({'api': 'Paths.' + method, 'literal': key})
                shader_refs = re.findall(r'''\b(?:initLuaShader|createRuntimeShader|CustomShader)\(\s*['"]([^'"$]+)['"]\s*[,)]''', text)
                entry = {'path': src, 'dialect': 'Lua' if path.suffix == '.lua' else 'HScript',
                         'references': references, 'shader_references': shader_refs,
                         'syntax_check': 'not_run', 'execution': 'not_run'}
                self.catalog['scripts'].append(entry)
                for key in shader_refs:
                    if not any(stem.endswith('/shaders/' + key) for stem in shader_pairs):
                        self.finding('warning', 'unresolved_script_shader', src, 'Literal shader reference has no matching source pair/component.', shader=key)

    def menu_status(self):
        """Distinguish week/menu chart selections from supplied auxiliary/unused files."""
        bindings = defaultdict(list)
        for week in self.catalog['weeks']:
            for song in week['songs']:
                for difficulty, path in song['charts'].items():
                    if path:
                        bindings[path].append({'week': week['id'], 'song': song['name'], 'difficulty': difficulty,
                            'freeplay': not week['hideFreeplay'],
                            'story': not week['hideStoryMode'] and difficulty in week['available_story_difficulties']})

        charts = {chart['path']: chart for chart in self.catalog['charts']}
        for path, chart in charts.items():
            chart['menu_bindings'] = bindings.get(path, [])
            if chart['auxiliary_animation_chart']:
                chart['classification'] = 'animation_auxiliary'
            elif chart['notes'] == 0:
                chart['classification'] = 'empty_placeholder'
            elif path in bindings:
                chart['classification'] = 'menu_chart'
            else:
                chart['classification'] = 'unreferenced_chart'
            if chart['notes'] == 0 and path in bindings:
                self.finding('error', 'empty_menu_chart', path, 'Current week difficulties select an empty chart; original notes have not been supplied.')

        for finding in self.findings:
            path = finding['path']
            chart = charts.get(path)
            if chart is None:
                continue
            finding['menu_referenced'] = path in bindings
            if chart['classification'] in ['animation_auxiliary', 'empty_placeholder'] and path not in bindings:
                if finding['code'] == 'invalid_chart_speed':
                    finding['severity'] = 'info'
                    finding['triage'] = 'Animation-only data does not need gameplay scroll speed.' if chart['classification'] == 'animation_auxiliary' else 'Empty supplied placeholder; no current week/menu binding selects it.'
            elif finding['code'] == 'missing_instrumental' and path not in bindings:
                finding['severity'] = 'warning'
                finding['triage'] = 'Supplied unused/test chart has no original audio; not selected by current weeks. Content remains unavailable.'

        for chart in charts.values():
            related = [finding for finding in self.findings if finding['path'] == chart['path']]
            chart['finding_codes'] = sorted({f['code'] for f in related})
            if chart['classification'] in ['animation_auxiliary', 'empty_placeholder'] and not chart['menu_bindings']:
                chart['status'] = 'not_a_menu_difficulty'
            elif any(f['severity'] == 'error' for f in related):
                chart['status'] = 'static_error'
            elif any(f['severity'] == 'warning' for f in related):
                chart['status'] = 'needs_review'
            else:
                chart['status'] = 'static_pass'

        for week in self.catalog['weeks']:
            for song in week['songs']:
                song['difficulty_status'] = {difficulty:
                    {'status': charts[path]['status'] if path in charts else 'invalid_or_unsupported_chart' if path else 'not_supplied', 'chart': path}
                    for difficulty, path in song['charts'].items()}
                statuses = [item['status'] for item in song['difficulty_status'].values() if item['chart']]
                song['status'] = 'static_error' if any(s in ['static_error', 'invalid_or_unsupported_chart'] for s in statuses) else 'needs_review' if 'needs_review' in statuses else 'static_pass'
            week['status'] = 'static_error' if any(s['status'] == 'static_error' for s in week['songs']) else 'needs_review' if any(s['status'] == 'needs_review' for s in week['songs']) else 'static_pass'
        self.catalog['menu_chart_bindings'] = [
            {'path': path, 'status': charts[path]['status'] if path in charts else 'invalid_or_unsupported_chart',
             'bindings': values, 'finding_codes': charts[path]['finding_codes'] if path in charts else ['invalid_or_unsupported_chart']}
            for path, values in sorted(bindings.items())]

    def run(self):
        self.project_assets()
        self.parse_json()
        self.handlers()
        self.references()
        self.scripts_shaders()
        self.menu_status()
        physical_charts = 0
        for value in self.jsons.values():
            song = value.get('song') if isinstance(value, dict) and isinstance(value.get('song'), dict) else value
            if isinstance(song, dict) and isinstance(song.get('notes'), list) and 'bpm' in song:
                physical_charts += 1
        summary = {'status': 'issues_found' if self.findings else 'static_checks_passed', 'platform': self.platform,
            'scope': 'Static JSON, authored positions, selected resource paths, week/chart/audio bindings and literal event/shader references. No scripts executed; no visual, GPU or gameplay validation.',
            'counts': {**{key: len(value) for key, value in self.catalog.items()}, 'json_files_parsed': len(self.jsons),
                       'physical_chart_files': physical_charts, 'selected_runtime_files': len(self.runtime)},
            'findings_by_severity': dict(Counter(x['severity'] for x in self.findings)),
            'findings_by_code': dict(Counter(x['code'] for x in self.findings)),
            'asset_selection': 'Project.xml, officialBuild, first declaration wins; compare with tools/stage_current_assets.py',
            'production_source_sha256': {name: hashlib.sha256(text.encode()).hexdigest() for name, text in self.source.items()},
            'unverified': ['Script syntax and callbacks', 'Dynamic resource expressions and shader uniforms', 'Character animation prefix/frame matching',
                           'GPU shader compilation and 3D rendering', 'Audio timing/listening and device latency', 'Visual correctness of authored offsets',
                           'Mod ZIP contents and enabled external mod overrides', 'Non-sectioned Codename/V-Slice charts require their own adapter validation']}
        return summary, {'summary': summary, **self.catalog, 'runtime_files': self.runtime}, self.findings


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--platform', choices=['android', 'windows'], default='android')
    parser.add_argument('--output-dir', type=Path)
    args = parser.parse_args()
    root = args.root.resolve()
    output = args.output_dir or root / 'validation'
    output.mkdir(parents=True, exist_ok=True)
    summary, catalog, findings = Audit(root, args.platform).run()
    for name, data in [('summary', summary), ('catalog', catalog), ('findings', findings)]:
        (output / ('content-' + args.platform + '-' + name + '.json')).write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 1 if any(x['severity'] == 'error' for x in findings) else 0


if __name__ == '__main__':
    raise SystemExit(main())

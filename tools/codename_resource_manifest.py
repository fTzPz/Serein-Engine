#!/usr/bin/env python3
"""Resolve imported resource expectations while retaining upstream provenance.

Two imported shaders were intentionally corrected before the build20007 runtime
freeze. Their reviewed local bytes are also covered by source_inputs() and the
native build proofs checked by the platform stagers/verifiers. Keep the original
import manifest intact; an unreviewed edit must still fail packaging.
"""
import copy
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCAL_RESOURCE_EDITS = {
    'assets/shaders/engine/editorWaveformsRainbow.frag': {
        'upstream_sha256': 'e9b285737f34905f2fb82646a2ed21a5aefb9e82c281b36462f915ea8200b187',
        'upstream_bytes': 2608,
        'sha256': 'e7df6fe1fdf0954b2d1683faae25a3008c3aebaea0dedfde659680bef3288188',
        'bytes': 2630,
        'reason': 'Use explicit float and vec2 conversions for GLES waveform coordinates.',
    },
    'assets/shaders/foxlite/flixel_sprite.vert': {
        'upstream_sha256': 'f87bff776d09b470a56a4ba175831c3a9c50e21d063af1c7f44891059f12474d',
        'upstream_bytes': 583,
        'sha256': '8f25234c7da66de4161c9de8fad98ec862b1236bc2780b5be439fa276ca02d53',
        'bytes': 562,
        'reason': 'Keep the MVP matrix macro on one line for shader-source preprocessing.',
    },
}


# The frozen source export intentionally omitted two duplicate audio paths
# and a video. Only these exact upstream entries can use this rule.
EXPORT_LAYOUT = {
    'assets/songs/test/song/Inst.ogg': ('assets/songs/test/Inst.ogg', 'f5a0296a90ecfc707be74b0a126afd9f4759354c0e5ab2a65f8df161157c9f30'),
    'assets/songs/test/song/Voices.ogg': ('assets/songs/test/Voices.ogg', '1c805c4a393b877f427d92634b8c0e5bb96ec0bc3ade0d22965b2d412feb3678'),
    'assets/videos/kickstarter.mp4': (None, 'd942671a33ebc171333ac822b66bea1da622f09b62411b93eb93fd64fb4ea4d0'),
}


def apply_export_layout(report, root):
    files = report['files']
    layout = report['export_layout'] = {}
    for original, (target, digest) in EXPORT_LAYOUT.items():
        if original not in files or (root / original).exists():
            continue
        source_record = json.loads((root / 'SOURCE_BUILD.json').read_text())
        if original not in source_record['excluded_input_paths'] or files[original]['sha256'] != digest:
            raise RuntimeError('Unreviewed export omission: ' + original)
        entry = files.pop(original)
        if target is not None:
            current = root / target
            if (target in files or not current.is_file() or current.stat().st_size != entry['bytes']
                    or hashlib.sha256(current.read_bytes()).hexdigest() != digest):
                raise RuntimeError('Relocated test audio differs: ' + target)
            files[target] = entry
        layout[original] = target


def load_manifest(source=None):
    source_root = Path(source).resolve() if source is not None else ROOT
    manifest = ROOT / 'tools/codename-runtime-imports.json'
    if not manifest.is_file():
        # Preserve the old standalone resource-pack workflow without assigning
        # build20007 runtime edits to its separate historical import manifest.
        return json.loads((ROOT / 'tools/codename-imports.json').read_text())
    report = copy.deepcopy(json.loads(manifest.read_text()))
    apply_export_layout(report, source_root)
    for name, edit in LOCAL_RESOURCE_EDITS.items():
        entry = report['files'].get(name)
        if (entry is None or entry.get('sha256') != edit['upstream_sha256']
                or entry.get('bytes') != edit['upstream_bytes']):
            raise RuntimeError('Reviewed resource upstream provenance differs: ' + name)
        path = source_root / name
        if (not path.is_file() or path.stat().st_size != edit['bytes']
                or hashlib.sha256(path.read_bytes()).hexdigest() != edit['sha256']):
            raise RuntimeError('Reviewed local resource differs: ' + name)
        entry.update({
            'sha256': edit['sha256'], 'bytes': edit['bytes'],
            'upstream_sha256': edit['upstream_sha256'],
            'upstream_bytes': edit['upstream_bytes'],
            'local_modification_reason': edit['reason'],
        })
    report['local_resource_edits'] = copy.deepcopy(LOCAL_RESOURCE_EDITS)
    return report

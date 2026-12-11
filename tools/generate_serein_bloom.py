#!/usr/bin/env python3
"""Reproduce the original Serein Bloom skeletal model and its local idle clip.

Only Python's standard library is required. Geometry is authored in MD5 Z-up
coordinates; the engine's pinned model loader converts it to scene Y-up.
"""
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'assets/shared/models3d'


def number(value):
    return f'{value:.6f}'.rstrip('0').rstrip('.') if value else '0'


def triple(values):
    return '( ' + ' '.join(number(value) for value in values) + ' )'


def main():
    joints = [
        ('core', -1, (0, 0, 0)),
        ('petal_east', 0, (56, 0, 15)),
        ('petal_north', 0, (0, 56, 15)),
        ('petal_west', 0, (-56, 0, 15)),
        ('petal_south', 0, (0, -56, 15)),
    ]
    vertices = []
    faces = []
    for joint in range(len(joints)):
        radius, height = (34, 154) if joint == 0 else (17, 100)
        ring_z = height * 0.45
        points = [(0, 0, 0), (radius, 0, ring_z), (0, radius, ring_z),
                  (-radius, 0, ring_z), (0, -radius, ring_z), (0, 0, height)]
        for side in range(4):
            first, second = 1 + side, 1 + (side + 1) % 4
            for face in [(first, second, 5), (second, first, 0)]:
                start = len(vertices)
                # Separate face vertices retain the model's deliberate flat facets.
                for index, uv in zip(face, [(0, 1), (0.5, 0), (1, 1)]):
                    vertices.append((joint, points[index], uv))
                faces.append((start, start + 1, start + 2))

    mesh = ['MD5Version 10', 'commandline "Serein original Bloom model"',
            f'numJoints {len(joints)}', 'numMeshes 1', 'joints {']
    for name, parent, position in joints:
        mesh.append(f' "{name}" {parent} {triple(position)} ( 0 0 0 )')
    mesh += ['}', 'mesh {', ' shader ""', f' numverts {len(vertices)}']
    for index, (_, _, uv) in enumerate(vertices):
        mesh.append(f' vert {index} ( {number(uv[0])} {number(uv[1])} ) {index} 1')
    mesh.append(f' numtris {len(faces)}')
    for index, face in enumerate(faces):
        mesh.append(f' tri {index} ' + ' '.join(map(str, face)))
    mesh.append(f' numweights {len(vertices)}')
    for index, (joint, position, _) in enumerate(vertices):
        mesh.append(f' weight {index} {joint} 1 {triple(position)}')
    mesh.append('}')

    frames = 65
    clip = ['MD5Version 10', 'commandline "Serein original Bloom idle animation"',
            f'numFrames {frames}', f'numJoints {len(joints)}', 'frameRate 32',
            'numAnimatedComponents 12', 'hierarchy {', ' "core" -1 0 0']
    for index, (name, parent, _) in enumerate(joints[1:]):
        clip.append(f' "{name}" {parent} 7 {index * 3}')
    clip += ['}', 'bounds {']
    clip += [' ( -112 -112 -2 ) ( 112 112 156 )'] * frames
    clip += ['}', 'baseframe {']
    for _, _, position in joints:
        clip.append(f' {triple(position)} ( 0 0 0 )')
    clip.append('}')
    for frame in range(frames):
        openness = (1 - math.cos(2 * math.pi * frame / (frames - 1))) / 2
        values = []
        for _, _, position in joints[1:]:
            values += [position[0] * (1 + 0.5 * openness),
                       position[1] * (1 + 0.5 * openness),
                       position[2] + 16 * openness]
        clip.append(f'frame {frame} {{ ' + ' '.join(number(v) for v in values) + ' }')

    sidecar = {
        'animation': 'bloom',
        'animations': [{'name': 'bloom', 'path': 'models3d/serein-bloom-idle.md5anim',
                        'loop': True, 'stitchFinalFrame': False}],
    }
    DEST.mkdir(parents=True, exist_ok=True)
    (DEST / 'serein-bloom.md5mesh').write_text('\n'.join(mesh) + '\n')
    (DEST / 'serein-bloom-idle.md5anim').write_text('\n'.join(clip) + '\n')
    (DEST / 'serein-bloom.md5mesh.json').write_text(json.dumps(sidecar, indent=2) + '\n')
    print(f'Serein Bloom: {len(vertices)} vertices, {len(faces)} triangles, '
          f'{len(joints)} joints, {frames} animation frames.')


if __name__ == '__main__':
    main()

#!/usr/bin/env python3
"""Audit level order and difficulty intersections against an installed pack, offline."""
import argparse
import json
from pathlib import Path
import re
import sys

if __package__:
    from .preview5_local import LOCK, catalog, matches
else:
    from preview5_local import LOCK, catalog, matches


def campaigns(playlists, songs):
    """Report only complete playlists. A difficulty must be available on every track."""
    runs = []
    for level, ids in playlists.items():
        if not ids or not all(isinstance(s, str) and s in songs for s in ids):
            raise ValueError(f"{level} has a missing or invalid track")
        for suffix, choices in songs[ids[0]].items():
            shared = [d for d in choices if all(d in songs[s].get(suffix, ()) for s in ids)]
            if shared:
                runs.append((level, suffix, shared))
        if not any(item[0] == level and not item[1] for item in runs):
            raise ValueError(f"No playable base campaign for {level}")
    return runs


def audit(root, entries):
    root = root.resolve(strict=True)

    def data(relative):
        path = (root / relative).resolve()
        if not path.is_relative_to(root) or not matches(path, entries[relative]):
            raise ValueError(f"Missing or different metadata at {relative}")
        return json.loads(path.read_bytes())

    songs = {}
    stages = set()
    for song, suffix, (_, metadata, _) in catalog(entries):
        info = data(metadata)["playData"]
        stage = info["stage"]
        if f"gameplay/stages/{stage}/{stage}.json" not in entries:
            raise ValueError(f"Missing stage definition for {song}{suffix}")
        stages.add(stage)
        choices = info["difficulties"]
        if not choices or len(set(choices)) != len(choices):
            raise ValueError(f"Invalid difficulties for {song}{suffix}")
        songs.setdefault(song, {})[suffix] = choices
    playlists = {Path(p).stem: data(p)["songs"] for p in sorted(entries)
                 if re.fullmatch(r"ui/story-mode/levels/[A-Za-z0-9_-]+\.json", p)}
    result = campaigns(playlists, songs)
    orphaned = set(songs) - {s for playlist in playlists.values() for s in playlist}
    if orphaned:
        raise ValueError(f"Unlisted songs {sorted(orphaned)}")
    return playlists, songs, stages, result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Local asset root containing gameplay and ui")
    args = parser.parse_args()
    lock = json.loads(LOCK.read_bytes())
    levels, songs, stages, result = audit(args.root, {f["path"]: f for f in lock["files"]})
    for level, suffix, shared in result:
        print(level + suffix, ", ".join(shared), " / ".join(levels[level]))
    mixes = sum(map(len, songs.values()))
    count = sum(len(ds) for m in songs.values() for ds in m.values())
    print(f"Metadata only. {len(levels)} levels, {len(songs)} songs, {mixes} variations, "
          f"{count} difficulty entries, {len(stages)} stage IDs, {len(result)} playlists.")
    print("No charts, assets, runtime scripts or rendering were tested.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, TypeError, ValueError) as error:
        sys.exit(str(error))

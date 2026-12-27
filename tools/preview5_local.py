#!/usr/bin/env python3
"""Check an existing local Preview 5 checkout. Never downloads or synthesizes assets."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys

LOCK = Path(__file__).with_name("preview5-assets.lock.json")
VIDEOS = {
    "gameplay/songs/darnell/story/cutscene.mp4": "darnellCutscene.mp4",
    "gameplay/songs/darnell/story/cutscene-censored.mp4": "darnellCutsceneCensored.mp4",
    "gameplay/songs/2hot/cutscene.mp4": "2hotCutscene.mp4",
    "gameplay/songs/blazin/cutscene.mp4": "blazinCutscene.mp4",
}

TANK_VIDEOS = {
    "gameplay/songs/ugh/cutscene.mkv": "ughCutscene.mkv",
    "gameplay/songs/guns/cutscene.mkv": "gunsCutscene.mkv",
    "gameplay/songs/stress/story/cutscene.mkv": "stressCutscene.mkv",
    "gameplay/songs/stress/story/cutscene-censored.mkv": "stressCutsceneCensored.mkv",
    "gameplay/songs/stress/pico/cutscene.mkv": "stressPicoCutscene.mkv",
    "gameplay/songs/stress/pico/cutscene-censored.mkv": "stressPicoCutsceneCensored.mkv",
}
ALL_VIDEOS = {**VIDEOS, **TANK_VIDEOS}


def catalog(entries):
    """Match only song-level files. Nested cutscene metadata is not a playable song."""
    rows = []
    for path in sorted(entries):
        match = re.fullmatch(r"gameplay/songs/([^/]+)/\1-chart(-[a-zA-Z0-9_-]+)?\.json", path)
        if not match:
            continue
        song, suffix = match[1], match[2] or ""
        root = f"gameplay/songs/{song}/"
        paths = [path, f"{root}{song}-metadata{suffix}.json", f"{root}Inst{suffix}.ogg"]
        if not all(name in entries for name in paths):
            raise ValueError(f"Incomplete lock entry for {song}{suffix}")
        rows.append((song, suffix, paths))
    return rows


def matches(path, entry):
    if not path.is_file() or path.stat().st_size != entry["size"]:
        return False
    digest = hashlib.sha1(("blob %d\0" % entry["size"]).encode("ascii"))
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest() == entry["sha"]


def stage_videos(root, dest, files, selection=VIDEOS):
    sources = []
    for relative, name in selection.items():
        src = (root / relative).resolve()
        target = dest / name
        if not src.is_relative_to(root) or not matches(src, files[relative]):
            raise ValueError(f"Missing or modified video: {relative}")
        if target.is_symlink() or (target.exists() and not matches(target, files[relative])):
            raise ValueError(f"Refusing to overwrite {target}")
        if not target.exists():
            sources.append((src, target, files[relative]))
    dest.mkdir(parents=True, exist_ok=True)
    created = []
    try:
        for src, target, entry in sources:
            with src.open("rb") as source, target.open("xb") as output:
                created.append(target)
                shutil.copyfileobj(source, output)
            if not matches(target, entry):
                raise ValueError(f"Copy mismatch: {target}")
    except BaseException:
        for target in created:
            target.unlink(missing_ok=True)
        raise
    return len(created)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Local asset pack containing gameplay/songs")
    parser.add_argument("--videos", type=Path, help="Optional output, normally the game's mods/videos")
    parser.add_argument("--tank-videos", type=Path, help="Optional output for six verified Week 7 videos")
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    lock = json.loads(LOCK.read_text(encoding="utf-8"))
    files = {f["path"]: f for f in lock["files"]}
    rows = catalog(files)
    failed = 0
    for song, suffix, paths in rows:
        errors = [p for p in paths if not (root/p).resolve().is_relative_to(root)
                  or not matches(root/p, files[p])]
        if errors:
            failed += 1
            print("Missing or modified:", song + suffix, *errors)
    print(f"Chart + metadata + instrumental: {len(rows)-failed}/{len(rows)} at {lock['assetsCommit']}")
    if args.videos and args.tank_videos and args.videos.resolve() == args.tank_videos.resolve():
        print("Verified videos copied:", stage_videos(root, args.videos.resolve(), files, ALL_VIDEOS))
    else:
        if args.videos:
            print("Verified videos copied:", stage_videos(root, args.videos.resolve(), files))
        if args.tank_videos:
            print("Verified Week 7 videos copied:", stage_videos(root, args.tank_videos.resolve(), files, TANK_VIDEOS))
    return int(failed != 0)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError) as error:
        sys.exit(str(error))

#!/usr/bin/env python3
"""Install the local Preview 5 release ZIP or the unpacked-assets ZIP into Serein.

Read data files only. Do not fetch media, launch the game, or enable script execution.
The original checkout verifier remains strict about source-only files and line endings.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import stat
import sys
import tempfile
import zipfile

if __package__:
    from .preview5_local import LOCK, matches
    from .verify_preview5 import spaghetti_files, valid, zip_index
    from .preview5_campaigns import audit
else:
    from preview5_local import LOCK, matches
    from verify_preview5 import spaghetti_files, valid, zip_index
    from preview5_campaigns import audit

# These five source files are not shipped in either distribution. Never waive a runtime asset.
SOURCE_ONLY = {"gameplay/songs/README.md", "gameplay/characters/README.md",
               "ui/fonts/LICENSE.md", "ui/fonts/bold.fla", "ui/fonts/default.fla"}
TEXT = {".json", ".hxc", ".md", ".xml", ".frag", ".srt", ".txt"}


def release_files():
    raw = json.loads(LOCK.read_bytes())["files"]
    files = {f["path"]: f for f in raw}
    if len(files) != len(raw) or not SOURCE_ONLY.issubset(files):
        raise ValueError("Invalid Preview 5 source inventory")
    return {p: f for p, f in files.items() if p not in SOURCE_ONLY}


def extract(archive, entry, spec, target):
    if (entry is None or entry.flag_bits & 1 or stat.S_ISLNK(entry.external_attr >> 16)
            or not spec["size"] <= entry.file_size <= 2 * spec["size"]):
        raise ValueError(f"Missing, invalid or unexpected size: {target.name}")
    target.parent.mkdir(parents=True, exist_ok=True)
    converted = False
    if entry.file_size != spec["size"]:
        if target.suffix not in TEXT:
            raise ValueError(f"Binary size mismatch: {entry.filename}")
        raw = archive.read(entry)
        data = raw.replace(b"\r\n", b"\n")
        if data.replace(b"\n", b"\r\n") != raw or len(data) != spec["size"]:
            raise ValueError(f"Unexpected line endings: {entry.filename}")
        with target.open("xb") as out:
            out.write(data)
        converted = True
    else:
        with archive.open(entry) as src, target.open("xb") as out:
            for chunk in iter(lambda: src.read(1024 * 1024), b""):
                out.write(chunk)
    if not matches(target, spec):
        raise ValueError(f"Digest mismatch: {entry.filename}")
    return converted


def prepare(source, destination, files, prefix=None, validate=None):
    if not files or any(not valid(p) or not p.startswith(("gameplay/", "ui/")) for p in files):
        raise ValueError("Invalid asset path")
    if len({p.casefold() for p in files}) != len(files):
        raise ValueError("Ambiguous resource names")
    if destination.exists() or destination.is_symlink() or destination.name in ("", ".", ".."):
        raise ValueError("Choose a new pack directory")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent, prefix=".serein-p5-") as work:
        pack = Path(work) / "pack"
        changed = 0
        with zipfile.ZipFile(source) as archive:
            root, entries = zip_index(archive, files, prefix)
            start = root + "/" if root else ""
            for path, spec in files.items():
                try:
                    changed += extract(archive, entries.get(start + path), spec, pack / path)
                except ValueError as exc:
                    raise ValueError(f"{path}: {exc}") from exc
        if validate is not None:
            validate(pack, files)
        descriptor = {"name": "Preview 5", "description": "Native campaigns and Freeplay mixes for Serein",
                      "runsGlobally": False, "color": [84, 138, 220]}
        (pack / "pack.json").write_text(json.dumps(descriptor, indent=2) + "\n", encoding="utf-8")
        if destination.exists() or destination.is_symlink():
            raise ValueError("Destination appeared during import")
        pack.rename(destination)
    return changed


def validate_pack(root, files):
    levels, songs, stages, runs = audit(root, files)
    print(f"{len(levels)} levels, {len(songs)} songs, {len(stages)} stages, {len(runs)} campaigns")
    print("Difficulties:", dict(Counter(diff for mixes in songs.values()
                                        for options in mixes.values() for diff in options)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--install", required=True, type=Path, help="New folder, e.g. example_mods/Preview5")
    parser.add_argument("--prefix", help="Single ZIP root above gameplay and ui")
    parser.add_argument("--spaghetti-only", action="store_true")
    args = parser.parse_args()
    files = release_files()
    if args.spaghetti_only:
        files = spaghetti_files(files)
    converted = prepare(args.archive, args.install, files, args.prefix, validate_pack)
    print(f"Installed {len(files)} verified resources including {converted} normalized text files in {args.install}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, TypeError, RuntimeError, zipfile.BadZipFile) as exc:
        sys.exit(f"Import failed: {exc}")

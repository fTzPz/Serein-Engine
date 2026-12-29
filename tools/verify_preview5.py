#!/usr/bin/env python3
"""Verify a local Preview 5 folder or ZIP. Copy verified resources only with --install."""
import argparse
from collections import Counter
from contextlib import ExitStack
import hashlib
import json
from pathlib import Path
import stat
import tempfile
import sys
import zipfile

if __package__:
    from .preview5_local import LOCK, ALL_VIDEOS, catalog, matches
else:
    from preview5_local import LOCK, ALL_VIDEOS, catalog, matches


def valid(path):
    return "\\" not in path and ":" not in path and all(
        part not in ("", ".", "..") for part in path.split("/"))


def zip_index(archive, files, prefix=None):
    """Select one asset tree. Never combine similarly named files from two packs."""
    entries = {}
    roots = set()
    for entry in archive.infolist():
        name = entry.filename
        if entry.is_dir() or not valid(name):
            continue
        parts = name.split("/")
        for i, part in enumerate(parts):
            if part not in ("gameplay", "ui"):
                continue
            path = "/".join(parts[i:])
            if path not in files:
                continue
            root = "/".join(parts[:i])
            roots.add(root)
            if name in entries:
                raise ValueError(f"Duplicate ZIP entry {name}")
            entries[name] = entry
            break
    if not roots:
        raise ValueError("No matching gameplay/ or ui/ resources. This ZIP may use a different layout or embedded assets.")
    if prefix is None:
        if len(roots) != 1:
            raise ValueError("Choose one pack with --prefix. Candidates: " +
                             ", ".join(sorted(x or "." for x in roots)[:16]))
        prefix = next(iter(roots))
    else:
        prefix = "" if prefix == "." else prefix.rstrip("/")
        if prefix not in roots:
            raise ValueError("Unknown pack prefix")
    return prefix, entries


def zip_status(archive, entry, spec):
    if entry is None:
        return "missing"
    if (entry.file_size != spec["size"] or entry.flag_bits & 1
            or stat.S_ISLNK(entry.external_attr >> 16)):
        return "mismatch"
    digest = hashlib.sha1(("blob %d\0" % entry.file_size).encode("ascii"))
    with archive.open(entry) as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return "ok" if digest.hexdigest() == spec["sha"] else "mismatch"


def inspect(root, files, prefix=None):
    root = root.resolve(strict=True)
    if not files or any(not valid(path) for path in files):
        raise ValueError("Invalid resource manifest")
    if root.is_dir():
        if prefix is not None:
            raise ValueError("Use --prefix only with a ZIP")
        results = {}
        for path, spec in files.items():
            local = root / path
            if not local.resolve().is_relative_to(root):
                results[path] = "mismatch"
            elif not local.is_file():
                results[path] = "missing"
            else:
                results[path] = "ok" if matches(local, spec) else "mismatch"
        return results
    with zipfile.ZipFile(root) as archive:
        folder, entries = zip_index(archive, files, prefix)
        start = folder + "/" if folder else ""
        return {path: zip_status(archive, entries.get(start + path), spec)
                for path, spec in files.items()}


def install(root, destination, files, prefix=None):
    """Stage only manifest entries in a new directory. No executable is launched."""
    root = root.resolve(strict=True)
    if not files or any(not valid(path) or not path.startswith(("gameplay/", "ui/")) for path in files):
        raise ValueError("Invalid resource manifest")
    if len({path.casefold() for path in files}) != len(files):
        raise ValueError("Case collision in resource manifest")
    if destination.exists() or destination.is_symlink() or destination.name in ("", ".", ".."):
        raise ValueError("Choose a new, unused pack directory")
    if root.is_dir() and destination.resolve().is_relative_to(root):
        raise ValueError("Keep the installed pack outside its source directory")
    with ExitStack() as stack:
        if root.is_dir():
            if prefix is not None:
                raise ValueError("Use --prefix only with a ZIP")

            def open_source(relative, size):
                source = (root / relative).resolve()
                if not source.is_relative_to(root) or not source.is_file() or source.stat().st_size != size:
                    raise ValueError(f"Missing or different local file: {relative}")
                return source.open("rb")
        else:
            archive = stack.enter_context(zipfile.ZipFile(root))
            folder, entries = zip_index(archive, files, prefix)
            start = folder + "/" if folder else ""

            def open_source(relative, size):
                entry = entries.get(start + relative)
                if (entry is None or entry.file_size != size or entry.flag_bits & 1
                        or stat.S_ISLNK(entry.external_attr >> 16)):
                    raise ValueError(f"Missing or unsupported ZIP entry: {relative}")
                return archive.open(entry)

        destination.parent.mkdir(parents=True, exist_ok=True)
        work = Path(stack.enter_context(tempfile.TemporaryDirectory(
            dir=destination.parent, prefix=".serein-install-")))
        pack = work / "pack"
        for relative, expected in files.items():
            output = pack / relative
            output.parent.mkdir(parents=True, exist_ok=True)
            size = expected["size"]
            with open_source(relative, size) as source, output.open("xb") as target:
                remaining = size
                while remaining:
                    chunk = source.read(min(remaining, 1024 * 1024))
                    if not chunk:
                        raise ValueError(f"Short resource: {relative}")
                    target.write(chunk)
                    remaining -= len(chunk)
                if source.read(1):
                    raise ValueError(f"Long resource: {relative}")
            if not matches(output, expected):
                raise ValueError(f"Resource mismatch: {relative}")
        if destination.exists() or destination.is_symlink():
            raise ValueError("Destination appeared during installation")
        pack.rename(destination)
    return len(files)


def spaghetti_files(files):
    """The standalone level has its own cast, stage and song folder."""
    prefixes = ("gameplay/songs/spaghetti/", "gameplay/characters/sserafim-",
                "gameplay/stages/sserafim/", "ui/freeplay/albums/spaghetti.",
                "ui/freeplay/albums/spaghetti-text.", "ui/story-mode/props/spaghetti.",
                "ui/freeplay/characters/sserafim-", "ui/editors/chart-editor/events/sserafim")
    level = "ui/story-mode/levels/sserafim.json"
    subset = {p: spec for p, spec in files.items() if p in (level, "ui/story-mode/levels/sserafim.png") or p.startswith(prefixes)}
    required = {level, "gameplay/songs/spaghetti/Voices-sserafim-sakura.ogg"}
    if (not required.issubset(subset) or any(not any(p.startswith(base) for p in subset) for base in prefixes)
            or [(name, suffix) for name, suffix, _ in catalog(subset)] != [("spaghetti", "")]):
        raise ValueError("Incomplete Spaghetti manifest")
    return subset


def report(files, results, verbose=False):
    incomplete = []
    rows = catalog(files)
    for song, suffix, required in rows:
        if any(results[p] != "ok" for p in required):
            incomplete.append(song + suffix)
    print("Matching chart + metadata + instrumental sets:",
          len(rows) - len(incomplete), "/", len(rows))
    if incomplete:
        print("Incomplete or different sets:", ", ".join(incomplete))
    vocals = [p for p in files if p.startswith("gameplay/songs/")
              and Path(p).name.startswith("Voices") and p.endswith(".ogg")]
    missing = [p for p in vocals if results[p] != "ok"]
    print("Matching vocal files:", len(vocals) - len(missing), "/", len(vocals))
    if missing:
        print("Check vocals for:", ", ".join(sorted({p.split("/")[2] for p in missing})))
    for relative, target in ALL_VIDEOS.items():
        if relative in results:
            print(target, results[relative])
    for section in ("gameplay/songs/", "gameplay/characters/", "gameplay/stages/", "ui/"):
        counts = Counter(status for path, status in results.items() if path.startswith(section))
        print(section, counts["ok"], "/", sum(counts.values()))
    if verbose:
        for path, status in results.items():
            if status != "ok":
                print(status.upper(), path)
    totals = {"ok": 0, "missing": 0, "mismatch": 0}
    totals.update(Counter(results.values()))
    print(json.dumps(totals))
    return int(totals["missing"] != 0 or totals["mismatch"] != 0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Local asset pack root or ZIP")
    parser.add_argument("--prefix", help="ZIP folder directly above gameplay/ and ui/. Use . for the top level.")
    parser.add_argument("--spaghetti-only", action="store_true",
                        help="Check or install only the Spaghetti level, its stage, cast and song files")
    parser.add_argument("--verbose", action="store_true", help="List every missing and different file")
    parser.add_argument("--install", type=Path, metavar="NEW_PACK_DIR",
                        help="After a complete match, install into a new folder such as mods/Preview5")
    args = parser.parse_args()
    lock = json.loads(LOCK.read_text(encoding="utf-8"))
    files = {f["path"]: f for f in lock["files"]}
    if len(files) != len(lock["files"]):
        raise ValueError("Duplicate manifest paths")
    if args.spaghetti_only:
        files = spaghetti_files(files)
    status = report(files, inspect(args.root, files, args.prefix), args.verbose)
    if args.install is not None:
        if status:
            print("Installation skipped. The pack must match the pinned manifest.", file=sys.stderr)
        else:
            count = install(args.root, args.install, files, args.prefix)
            print(f"Installed {count} verified files in {args.install}. No mod settings were changed.")
    return status


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, zipfile.BadZipFile, RuntimeError) as error:
        print("Verification failed:", error, file=sys.stderr)
        sys.exit(2)

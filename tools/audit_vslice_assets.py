#!/usr/bin/env python3
"""Compare pristine upstream assets against a candidate tree without modifying either."""
import argparse
import hashlib
import json
from pathlib import Path

def inventory(root):
    if not root.is_dir():
        raise ValueError(f"Not a directory: {root}")
    result = {}
    for path in sorted(root.rglob("*")):
        if path.is_symlink() or not path.is_file():
            continue
        if path.suffix.lower() not in {".json", ".xml", ".png", ".ogg", ".mp3", ".wav", ".atlas"}:
            continue
        with path.open("rb") as stream:
            result[path.relative_to(root).as_posix()] = hashlib.file_digest(stream, "sha256").hexdigest()
    if not result:
        raise ValueError(f"No supported assets in {root}")
    return result

def compare(reference, candidate):
    return {
        "missing": sorted(reference.keys() - candidate.keys()),
        "changed": sorted(p for p in reference.keys() & candidate.keys() if reference[p] != candidate[p]),
        "extra": sorted(candidate.keys() - reference.keys()),
        "identical": sum(reference[p] == candidate[p] for p in reference.keys() & candidate.keys()),
    }

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path, help="Pristine official asset subtree")
    parser.add_argument("candidate", type=Path, help="Corresponding Serein subtree, same relative layout")
    args = parser.parse_args()
    if args.reference.resolve() == args.candidate.resolve():
        parser.error("Use two distinct directories")
    report = compare(inventory(args.reference), inventory(args.candidate))
    print(json.dumps(report, indent=2, ensure_ascii=False))
    return int(bool(report["missing"] or report["changed"]))

if __name__ == "__main__":
    raise SystemExit(main())

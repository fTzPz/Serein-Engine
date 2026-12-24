#!/usr/bin/env python3
"""Verify a local official Preview 5 asset checkout without copying or building it."""
import argparse
import hashlib
import json
from pathlib import Path

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Funkin.assets checkout containing gameplay and ui")
    args = parser.parse_args()
    root = args.root.resolve()
    lock = json.loads(Path(__file__).with_name("preview5-assets.lock.json").read_text(encoding="utf-8"))
    counts = {"ok": 0, "missing": 0, "mismatch": 0}
    for entry in lock["files"]:
        path = root / entry["path"]
        if not path.resolve().is_relative_to(root):
            counts["mismatch"] += 1
            print("UNSAFE", entry["path"])
            continue
        if not path.is_file():
            counts["missing"] += 1
            print("MISSING", entry["path"])
            continue
        size = path.stat().st_size
        digest = hashlib.sha1(("blob %d\0" % size).encode("ascii"))
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        if size != entry["size"] or digest.hexdigest() != entry["sha"]:
            counts["mismatch"] += 1
            print("MISMATCH", entry["path"])
        else:
            counts["ok"] += 1
    print(json.dumps(counts))
    return int(counts["missing"] != 0 or counts["mismatch"] != 0)

if __name__ == "__main__":
    raise SystemExit(main())

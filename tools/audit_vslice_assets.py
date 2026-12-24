#!/usr/bin/env python3
"""Compare pristine upstream assets against a candidate tree without modifying either."""
import argparse
import hashlib
import json
import xml.etree.ElementTree as ET
import struct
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

def validate_atlases(root):
    issues = []
    for path in sorted(root.rglob("*.xml")):
        if path.is_symlink():
            continue
        try:
            atlas = ET.parse(path).getroot()
            if atlas.tag != "TextureAtlas":
                continue
            image = path.parent / atlas.attrib.get("imagePath", path.stem + ".png")
            if not image.resolve().is_relative_to(root.resolve()):
                raise ValueError("Atlas image escapes asset root")
            with image.open("rb") as stream:
                header = stream.read(24)
            if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
                raise ValueError("Invalid PNG header")
            width, height = struct.unpack(">II", header[16:24])
            names = set()
            for frame in atlas.findall("SubTexture"):
                name = frame.attrib["name"]
                x, y, w, h = (int(frame.attrib[k]) for k in ("x", "y", "width", "height"))
                if name in names:
                    issues.append(f"{path.relative_to(root)}: duplicate frame {name}")
                names.add(name)
                if min(x, y) < 0 or min(w, h) <= 0 or x+w > width or y+h > height:
                    issues.append(f"{path.relative_to(root)}: frame outside texture: {name}")
        except (OSError, ValueError, KeyError, ET.ParseError) as exc:
            issues.append(f"{path.relative_to(root)}: {exc}")
    return issues

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path, help="Pristine official asset subtree")
    parser.add_argument("candidate", type=Path, help="Corresponding Serein subtree, same relative layout")
    args = parser.parse_args()
    if args.reference.resolve() == args.candidate.resolve():
        parser.error("Use two distinct directories")
    report = compare(inventory(args.reference), inventory(args.candidate))
    report["atlas_issues"] = validate_atlases(args.candidate)
    print(json.dumps(report, indent=2, ensure_ascii=False))
    return int(bool(report["missing"] or report["changed"] or report["atlas_issues"]))

if __name__ == "__main__":
    raise SystemExit(main())

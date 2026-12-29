"""Check character animation bindings in Sparrow, Packer and Animate atlas metadata."""
import argparse
import json
from pathlib import Path
import xml.etree.ElementTree as ET
from functools import lru_cache
import re


@lru_cache(maxsize=128)
def frames(path):
    """Check names and physical rectangles without expanding texture pixels."""
    names = set()
    if path.suffix == ".xml":
        tree = ET.parse(path).getroot()
        if tree.tag != "TextureAtlas":
            raise ValueError(f"{path} is not a Sparrow atlas")
        rows = ((e.get("name"), [e.get(k) for k in ("x", "y", "width", "height")])
                for e in tree.findall("SubTexture"))
    else:
        lines = path.read_text(encoding="utf-8-sig").splitlines()
        rows = [(s.rpartition("=")[0].strip(), s.rpartition("=")[2].split())
                for s in lines if s.strip() and not s.lstrip().startswith("#")]
    for name, crop in rows:
        if not name or name in names or len(crop) != 4:
            raise ValueError(f"{path} invalid or duplicate frame {name}")
        x, y, w, h = map(int, crop)
        if min(x, y) < 0 or min(w, h) < 1:
            raise ValueError(f"{path} invalid frame size for {name}")
        names.add(name)
    if not names:
        raise ValueError(f"{path} empty atlas")
    return names


def missing_indices(names, prefix, indices):
    matching = [name[len(prefix):] for name in names if name.startswith(prefix)]
    if not matching:
        raise ValueError(f"Missing animation prefix {prefix!r}")
    numbers = (re.fullmatch(r"\s*([0-9]+)(?:\.png)?", s, re.I) for s in matching)
    available = {int(match[1]) for match in numbers if match}
    return [i for i in indices if type(i) is not int or i not in available]


def animate_index(data):
    def length(symbol):
        return max((frame["I"] + frame.get("DU", 1) for layer in symbol["TL"]["L"]
                    for frame in layer["FR"]), default=0)
    timeline = data["AN"]
    return {"symbols": {s["SN"]: length(s) for s in [timeline, *data["SD"]["S"]]},
            "labels": [frame["N"] for layer in timeline["TL"]["L"]
                       for frame in layer["FR"] if frame.get("N")]}


def check_animate(index, anim):
    name = anim["name"]
    if anim.get("atlasAnimType") == "framelabel":
        if name not in index["labels"]:
            raise ValueError(f"Missing timeline label {name!r}")
        return
    if name not in index["symbols"]:
        raise ValueError(f"Missing Animate symbol {name!r}")
    if any(type(i) is not int or not 0 <= i < index["symbols"][name] for i in anim.get("indices") or []):
        raise ValueError(f"Invalid Animate frame for {name!r}")


def audit(root, files=None, animate=None):
    base = root / "assets/shared"
    sheets, timelines, issues = set(), set(), []
    if animate is None:
        animate = {}
    count = 0

    def present(path):
        return (root / path).is_file() if files is None else path in files

    for path in sorted((base / "characters").glob("*.json")):
        data = json.loads(path.read_bytes())
        for anim in data.get("animations", []):
            keys = anim.get("atlasPath") or data.get("image", "")
            names = set()
            try:
                for key in keys.split(","):
                    stem = "assets/shared/images/" + key.strip().removeprefix("shared:")
                    if present(stem + "/Animation.json"):
                        key = stem + "/Animation.json"
                        if key not in animate:
                            animate[key] = animate_index(json.loads((root / key).read_bytes()))
                        check_animate(animate[key], anim)
                        timelines.add(stem)
                        count += 1
                        break
                    sheet = next((root / (stem + ext) for ext in (".xml", ".txt") if present(stem + ext)), None)
                    if sheet is None or not present(stem + ".png"):
                        raise ValueError(f"Missing PNG or sheet for {key}")
                    sheets.add(sheet)
                    names.update(frames(sheet))
                else:
                    bad = missing_indices(names, anim["name"], anim.get("indices") or [])
                    if bad:
                        raise ValueError(f"Missing indices {bad[:8]}")
                    count += 1
            except (OSError, KeyError, ValueError, TypeError, ET.ParseError) as exc:
                issues.append(f"{path.stem} {anim.get('anim')} / {exc}")
    if not count:
        issues.append("No character animations were checked")
    return count, sheets, timelines, issues


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--index", type=Path, help="Git paths, one per line. All inspected XML/TXT files must be local.")
    args = parser.parse_args()
    checked, sheets, timelines, issues = audit(args.root, set(args.index.read_text().splitlines()) if args.index else None)
    print(f"{checked} animations checked, {len(sheets)} sheets, {len(timelines)} Animate atlases, {len(issues)} issues")
    for issue in sorted(set(issues)):
        print(issue)
    raise SystemExit(int(bool(issues)))

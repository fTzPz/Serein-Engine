#!/usr/bin/env python3
"""Read-only coverage and structural audit of built-in Erect charts."""
import argparse
import json
import math
from pathlib import Path

SONGS = ("bopeebo", "fresh", "dad-battle", "spookeez", "south", "pico",
         "philly-nice", "blammed", "satin-panties", "high", "cocoa",
         "eggnog", "senpai", "roses", "thorns", "ugh", "darnell")

def finite(value):
    return type(value) in (int, float) and math.isfinite(value)

def audit(root):
    errors = []
    report = {}
    for song in SONGS:
        name = song + "-erect"
        counts = {}
        for difficulty in ("erect", "nightmare"):
            path = root / name / (name + "-" + difficulty + ".json")
            try:
                raw = json.loads(path.read_text(encoding="utf-8-sig"))
                chart = raw["song"] if isinstance(raw, dict) and isinstance(raw.get("song"), dict) else raw
                if not isinstance(chart, dict):
                    raise ValueError("invalid song object")
                for field in ("bpm", "speed"):
                    value = chart.get(field)
                    if not finite(value) or value <= 0:
                        raise ValueError("invalid " + field)
                sections = chart["notes"]
                if not isinstance(sections, list):
                    raise ValueError("invalid sections")
                count = 0
                for section in sections:
                    for note in section["sectionNotes"]:
                        if not isinstance(note, list) or len(note) < 3:
                            raise ValueError("invalid note")
                        t, lane, length = note[:3]
                        if not finite(t) or t < 0 or not finite(length) or length < 0:
                            raise ValueError("invalid note timing")
                        if not finite(lane) or lane != int(lane) or not 0 <= lane <= 7:
                            raise ValueError("invalid note lane")
                        count += 1
                if count == 0:
                    raise ValueError("empty chart")
                counts[difficulty] = count
            except (OSError, ValueError, TypeError, KeyError, AttributeError) as exc:
                errors.append(str(path) + ": " + str(exc))
        report[song] = counts
    return {"songs": report, "errors": errors,
            "valid_charts": sum(len(v) for v in report.values()),
            "expected_charts": len(SONGS) * 2}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1] / "assets/shared/data")
    result = audit(parser.parse_args().root)
    print(json.dumps(result, indent=2))
    raise SystemExit(1 if result["errors"] else 0)

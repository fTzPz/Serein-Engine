#!/usr/bin/env python3
"""Compare bundled weeks and both Freeplay menus with the pinned Preview 5 catalog, offline."""
import argparse
from collections import Counter
import json
from pathlib import Path

if __package__:
    from .audit_campaigns import ROOT, WEEKS, key, resolve
    from .preview5_local import LOCK, catalog
else:
    from audit_campaigns import ROOT, WEEKS, key, resolve
    from preview5_local import LOCK, catalog

# Ordered IDs in the pinned level metadata. The final level comes from the local pack.
LEVELS = {
    "tutorial": ["tutorial"],
    "week1": ["bopeebo", "fresh", "dadbattle"],
    "week2": ["spookeez", "south", "monster"],
    "week3": ["pico", "philly-nice", "blammed"],
    "week4": ["satin-panties", "high", "milf"],
    "week5": ["cocoa", "eggnog", "winter-horrorland"],
    "week6": ["senpai", "roses", "thorns"],
    "week7": ["ugh", "guns", "stress"],
    "weekend1": ["darnell", "lit-up", "2hot", "blazin"],
    "sserafim": ["spaghetti"],
}
BASIC = ("easy", "normal", "hard")
REMIX = ("erect", "nightmare")
SUFFIX = {"": "", "-erect": "", "-pico": "-(pico-mix)", "-bf": "-(bf-mix)"}


def folder(song, suffix):
    return ("dad-battle" if song == "dadbattle" else song) + SUFFIX[suffix]


def reference(entries):
    routes = {}
    for song, suffix, _ in catalog(entries):
        if suffix not in SUFFIX:
            raise ValueError(f"Unknown mix {song}{suffix}")
        for difficulty in REMIX if suffix == "-erect" else BASIC:
            name = folder(song, suffix)
            pair = name, difficulty
            if pair in routes:
                raise ValueError(f"Duplicate Preview 5 entry {pair}")
            routes[pair] = (suffix[1:] or "base", name + ("-erect" if suffix == "-erect" else ""))
    return routes


def audit(files, weeks, entries):
    expected = reference(entries)
    visible = [name for name, week in weeks.items() if not week.get("hideStoryMode")]
    if visible != list(LEVELS)[:-1]:
        raise ValueError(f"Unexpected built-in story order {visible}")
    found = {}
    for name, week in weeks.items():
        if week.get("hideFreeplay"):
            raise ValueError(f"Missing Freeplay week {name}")
        level, _, mix = name.partition("-")
        suffix = "-" + mix if mix else ""
        if level not in LEVELS or suffix not in ("", "-pico", "-bf"):
            raise ValueError(f"Unexpected built-in week {name}")
        wanted = [folder(s, suffix) for s in LEVELS[level] if (folder(s, suffix), "normal") in expected]
        songs = [key(row[0]) for row in week["songs"]]
        if not wanted or wanted != songs:
            raise ValueError(f"Track order mismatch for {name}: {songs} versus {wanted}")
        declared = [key(d.strip()) for d in (week.get("difficulties") or ",".join(BASIC)).split(",")]
        if not set(BASIC).issubset(declared) or len(set(declared)) != len(declared):
            raise ValueError(f"Invalid week difficulties for {name}")
        for song in songs:
            for difficulty in dict.fromkeys([*declared, *REMIX]):
                resolved = resolve(files, song, difficulty)
                if not resolved:
                    continue
                pair = song, difficulty
                if pair in found or pair not in expected or expected[pair][1] != resolved:
                    raise ValueError(f"Unexpected or duplicate route {pair} -> {resolved}")
                if f"assets/songs/{resolved}/Inst.ogg" not in files:
                    raise ValueError(f"Missing instrumental for {pair}")
                found[pair] = expected[pair][0]
    pending = {(song, diff) for song in LEVELS["sserafim"] for diff in BASIC}
    if set(expected) - set(found) != pending:
        raise ValueError(f"Unexpected missing routes {sorted((set(expected) - set(found)) ^ pending)}")
    return found, pending


def read_weeks():
    ids = (WEEKS / "weekList.txt").read_text(encoding="utf-8-sig").split()
    if len(set(ids)) != len(ids):
        raise ValueError("Duplicate week ID")
    return {name: json.loads((WEEKS / (name + ".json")).read_bytes()) for name in ids}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--index", type=Path, help="Repository-relative path list, one file per line")
    index = parser.parse_args().index
    files = (set(index.read_text(encoding="utf-8").splitlines()) if index else
             {p.relative_to(ROOT).as_posix() for name in ("shared/data", "songs")
              for p in (ROOT / "assets" / name).rglob("*") if p.is_file()})
    entries = {item["path"]: item for item in json.loads(LOCK.read_bytes())["files"]}
    found, pending = audit(files, read_weeks(), entries)
    print("Bundled routes by mix:", dict(Counter(found.values())))
    print("Requires local pack:", ", ".join("/".join(pair) for pair in sorted(pending)))

"""Static validation of built-in stage positions and character animation offsets."""
import json
import math
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
STAGES = ROOT / "assets/shared/stages"
CHARS = ROOT / "assets/shared/characters"
NAMES = ("stage", "spooky", "philly", "limo", "mall", "mallEvil",
         "school", "schoolEvil", "tank", "phillyStreets")
issues = []

def number(v):
    return type(v) in (int, float) and math.isfinite(v)

def pair(v):
    return isinstance(v, list) and len(v) == 2 and all(map(number, v))

def load(path):
    try:
        return json.loads(path.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError) as exc:
        issues.append(f"{path}: {exc}")
        return {}

for name in sorted(set(NAMES) | {path.stem for path in STAGES.glob("*.json")}):
    path = STAGES / (name + ".json")
    stage = load(path)
    for key in ("boyfriend", "girlfriend", "opponent"):
        if not pair(stage.get(key)):
            issues.append(f"{name}: invalid {key}")
    for key in ("camera_boyfriend", "camera_girlfriend", "camera_opponent"):
        if key in stage and not pair(stage[key]):
            issues.append(f"{name}: invalid {key}")
    for key in ("defaultZoom", "camera_speed"):
        if key == "camera_speed" and key not in stage:
            continue
        v = stage.get(key)
        if not number(v) or v <= 0:
            issues.append(f"{name}: invalid {key}")
    if name in ("school", "schoolEvil") and stage.get("stageUI") != "pixel":
        issues.append(f"{name}: missing pixel UI")
    print(name, "zoom:", stage.get("defaultZoom"), "positions:",
          [stage.get(k) for k in ("boyfriend", "girlfriend", "opponent")])

for path in sorted(CHARS.glob("*.json")):
    char = load(path)
    for key in ("position", "camera_position"):
        if key in char and not pair(char[key]):
            issues.append(f"{path.name}: invalid {key}")
    for anim in char.get("animations", []):
        if not pair(anim.get("offsets")):
            issues.append(f"{path.name}: invalid offsets for {anim.get('anim')}")
if not CHARS.is_dir():
    issues.append(f"Character directory missing: {CHARS}")
for issue in issues:
    print(issue, file=sys.stderr)
sys.exit(bool(issues))

#!/usr/bin/env python3
"""Read-only, offline checks for the packaged source. No compiler or build tools."""
import argparse
import json
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

if __package__:
    from .preview5_local import catalog, matches, ALL_VIDEOS
else:
    from preview5_local import catalog, matches, ALL_VIDEOS

ROOT = Path(__file__).resolve().parents[1]


def audit(root, index=None):
    """index, if provided, contains Git blob ids and sizes for a sparse checkout."""
    def load(path):
        return json.loads((root / path).read_text(encoding="utf-8-sig"))

    def present(path):
        p = root / path
        if p.is_file():
            return p.stat().st_size > 0
        return index is not None and path in index and index[path][1] > 0

    def exact(path, expected):
        if (root / path).is_file():
            return matches(root / path, expected)
        return index is not None and path in index and tuple(index[path]) == (expected["sha"], expected["size"])

    failures, warnings = [], []
    project = ET.parse(root / "Project.xml")
    ET.parse(root / "source/mobile/include_android.xml")
    # Lime injects directives between XML attributes. Check both orientations.
    template = (root / "source/mobile/android/template/app/src/main/AndroidManifest.xml").read_text("utf-8")
    ns = "{http://schemas.android.com/apk/res/android}"
    for exclude in ("portrait", "landscape"):
        xml = re.sub(r'::if \(WIN_ORIENTATION=="' + exclude + r'"\)::.*?::end::', "", template, flags=re.S)
        manifest = ET.fromstring(re.sub(r"::.*?::", "", xml))
        activities = {item.get(ns + "name"): item for item in manifest.iter("activity")}
        picker = activities.get("org.serein.engine.ChartFileActivity")
        if picker is None or picker.get(ns + "exported") != "false":
            failures.append("Expected private editor file picker activity")
            break
    app = project.find(".//app[@file]")
    installer = load("Serein_Dual_Platform_Installer/VERSIONS.json")
    android = load("tools/android-build-lock.json")
    deps = load("tools/dependency-lock.json")
    if (app is None or app.get("file") != "SereinEngine" or app.get("version") != "2.0.4"
            or app.get("version") not in installer["project"]):
        failures.append("Project / installer version or output name mismatch")
    for key, field in (("android_jdk", "java_major"), ("android_platform", "target_sdk"),
                       ("android_build_tools", "build_tools"), ("android_ndk", "ndk"),
                       ("gradle", "gradle")):
        if str(installer[key]) != str(android[field]):
            failures.append("Installer version mismatch for " + key)
    for name in ("openfl", "lime", "flixel", "hxcpp"):
        if installer["haxeflixel" if name == "flixel" else name] != deps[name]["version"]:
            failures.append("Wrong library version for " + name)
    optional = {"polymod": "SEREIN_VSLICE_POLYMOD", "hxcpp-debug-server": "SEREIN_DEBUG_SERVER"}
    for node in project.iter("haxelib"):
        name = node.attrib["name"]
        if name not in deps and optional.get(name) not in node.get("if", "").split():
            failures.append("Unpinned default dependency " + name)
    if android["android_tools"]["lime_commit"] != deps["lime"]["commit"]:
        failures.append("Android tools and Lime use different commits")
    if not re.fullmatch("[0-9a-f]{64}", deps["lime"]["native_sha256"]):
        failures.append("Missing Lime native digest")
    for name, entry in deps.items():
        if not re.fullmatch("[0-9a-f]{40}", entry["commit"]):
            failures.append("Invalid git revision for " + name)
        for patch in entry.get("patches", []):
            if not present(patch["path"]):
                failures.append("Missing patch " + patch["path"])
            for key in ("before_sha256", "after_sha256"):
                if not re.fullmatch("[0-9a-f]{64}", patch[key]):
                    failures.append("Invalid patch digest for " + name)
    for path in ("vendor/hscript-improved/hscript/Interp.hx",
                 "vendor/SScript-7.7.0/src/tea/SScript.hx"):
        if not present(path):
            failures.append("Missing source " + path)

    manifest = load("tools/preview5-assets.lock.json")["files"]
    files = {f["path"]: f for f in manifest}
    if len(files) != len(manifest):
        failures.append("Duplicate paths in Preview 5 manifest")
    rows = catalog(files)
    complete = pairs = video_matches = 0
    variants = {"": "", "-erect": "-erect", "-bf": "-(bf-mix)", "-pico": "-(pico-mix)"}
    different_audio = []
    audio_count = 0
    for name, variant, originals in rows:
        key = ("dad-battle" if name == "dadbattle" else name) + variants[variant]
        levels = ("-erect", "-nightmare") if variant == "-erect" else ("",)
        required = [f"assets/shared/data/{key}/{key}{level}.json" for level in levels]
        required.append(f"assets/songs/{key}/Inst.ogg")
        inst = required[-1]
        if present(inst):
            audio_count += 1
            if not exact(inst, files[originals[-1]]):
                different_audio.append(key)
        missing = [p for p in required if not present(p)]
        if missing:
            warnings.append("Missing packaged files " + ", ".join(missing))
        else:
            complete += 1
            pairs += int(variant == "-erect")

    print(f"{audio_count - len(different_audio)}/{audio_count} present instrumentals match exactly.")
    if different_audio:
        warnings.append(f"{len(different_audio)} different instrumental files. Encoding and tags can change a digest.")
    for path, target in ALL_VIDEOS.items():
        relative = "assets/videos/" + target
        expected = files[path]
        if not present(relative):
            warnings.append("Missing video " + target)
            continue
        if exact(relative, expected):
            video_matches += 1
        else:
            warnings.append("Different video " + target)
    print(f"{len(deps)} pinned libraries. {complete}/{len(rows)} chart + Inst sets by path, "
          f"including {pairs} Erect/Nightmare pairs. {video_matches}/{len(ALL_VIDEOS)} exact video matches.")
    print("Chart contents, vocals, offsets, runtime and installed libraries are outside this check.")
    return failures, warnings


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--strict-content", action="store_true", help="Fail on missing sets or different videos")
    args = parser.parse_args()
    try:
        failures, warnings = audit(ROOT)
    except (OSError, KeyError, TypeError, ValueError, ET.ParseError) as exc:
        print("Source check failed:", exc, file=sys.stderr)
        return 2
    for message in failures:
        print("ERROR", message)
    for message in warnings:
        print("WARNING", message)
    print(f"{len(failures)} source errors, {len(warnings)} content warnings")
    return int(bool(failures or (warnings and args.strict_content)))


if __name__ == "__main__":
    sys.exit(main())

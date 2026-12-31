#!/usr/bin/env python3
"""Read-only checks of a locally supplied Preview 5 playtest. No Haxe or game code runs."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import json
import math
from pathlib import Path
import re
import subprocess

if __package__:
    from .import_preview5_playtest import release_files
    from .preview5_campaigns import audit, bindings, catalog, voice_path
    from .preview5_local import matches
    from .audit_character_atlases import animate_index, check_animate
else:
    from import_preview5_playtest import release_files
    from preview5_campaigns import audit, bindings, catalog, voice_path
    from preview5_local import matches
    from audit_character_atlases import animate_index, check_animate

BASE = Path(__file__).resolve().parents[1]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def number(n):
    return type(n) in (float, int) and math.isfinite(n)


def decode(file):
    import numpy as np
    # Use the same decoder for all sample rates. Only aggregate levels/timing leave memory.
    def run(cmd):
        result = subprocess.run(cmd, capture_output=True, check=True, timeout=90)
        require(not result.stderr, f"Decode error at {file.name}: {result.stderr[:120]}")
        return result.stdout
    streams = json.loads(run(["ffprobe", "-v", "error", "-select_streams", "a",
                              "-show_entries", "stream=codec_name,start_time,duration,sample_rate,channels",
                              "-of", "json", str(file)]))["streams"]
    require(len(streams) == 1 and streams[0]["codec_name"] == "vorbis", f"Unexpected format: {file}")
    stream = streams[0]
    raw = run(["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-threads", "1",
               "-i", str(file), "-vn", "-f", "f32le", "-ac", "1", "-ar", "8000", "pipe:1"])
    data = np.frombuffer(raw, "<f4")
    duration = float(stream["duration"]) * 1000
    require(np.isfinite(data).all() and len(data) > 160 and abs(len(data)/8 - duration) < 40,
            f"Decoded length mismatch: {file.name}")
    power = (data[:len(data)//80*80].reshape(-1, 80)**2).mean(axis=1)
    audible = np.flatnonzero(power > 1e-6)  # 10 ms RMS above -60 dBFS
    require(len(audible), f"No signal at {file.name}")
    info = dict(ms=round(duration, 3), startMs=round(float(stream["start_time"])*1000, 3),
                rate=int(stream["sample_rate"]), firstMs=int(audible[0])*10, lastMs=int(audible[-1]+1)*10)
    if file.name.startswith("Inst"):
        return info, None
    # Spectral flux every 5 ms, centered on a 20 ms window. Peaks are only a diagnostic.
    frames = np.lib.stride_tricks.sliding_window_view(data, 160)[::40]
    spectrum = np.log1p(np.abs(np.fft.rfft(frames * np.hanning(160).astype("f")))*10)
    flux = np.maximum(0, np.diff(spectrum, axis=0)).mean(axis=1)
    return info, np.pad(flux, (3, 0))


def onset_check(flux, times, delay):
    """Compare hit times with transients. Do not infer a correction from different durations."""
    import numpy as np
    centers = np.unique(np.rint((np.asarray(times) - delay)/5).astype(int))
    centers = centers[(centers >= 100) & (centers < len(flux)-100)]
    if len(centers) < 10:
        return {"samples": len(centers)}
    curve = np.convolve(flux, np.hanning(11), mode="same")
    offsets = np.arange(-100, 101)
    values = curve[centers[:, None] + offsets].mean(axis=0)
    peak = int(np.argmax(values))
    return dict(samples=len(centers), peakMs=int(offsets[peak])*5,
                nearVs400=round(float(values[90:111].max()/max(1e-9,values[20],values[180])), 3))


def audio_inputs(entries, song, suffix, meta):
    info = meta["playData"]
    chars = info["characters"]
    folder = f"gameplay/songs/{song}/"
    inst = chars.get("instrumental", suffix[1:])
    offsets = meta.get("offsets") or {}
    table = offsets.get("altVocals", {}).get(inst)
    if table is None:
        table = offsets.get("vocals", {}) if not inst or inst == suffix[1:] else {}
    stems = {}
    for role in ("player", "opponent"):
        for voice in chars.get(role + "Vocals", [chars[role]]):
            path = voice_path(entries, folder, voice, suffix)
            if path:
                stems.setdefault(path, (role, table.get(chars[role], 0)))
    require(set(stems) == bindings(entries, song, suffix, info), "Unexpected voice selection")
    return stems


def mix_report(root, entries, media, song, suffix, paths):
    chart = json.loads((root / paths[0]).read_bytes())
    meta = json.loads((root / paths[1]).read_bytes())
    info = meta["playData"]
    inst = media[paths[2]][0] if media else None
    voices = audio_inputs(entries, song, suffix, meta)
    result = dict(id=song+suffix, stage=info["stage"], inst=paths[2], voices={}, charts={})
    for path, (role, delay) in voices.items():
        voice = dict(role=role, offsetMs=delay)
        if media:
            track = media[path][0]
            voice.update(lengthDeltaMs=round(track["ms"]-inst["ms"], 3),
                         tailMarginMs=round(inst["ms"]-track["lastMs"]-delay, 3))
        result["voices"][path] = voice
    for difficulty in info["difficulties"]:
        notes = chart["notes"][difficulty]
        require(notes and all(number(n["t"]) and n["t"] >= 0 and number(n.get("l",0))
                              and n.get("l",0) >= 0 and type(n["d"]) is int and 0 <= n["d"] <= 7
                              for n in notes), f"Invalid notes: {song}{suffix} {difficulty}")
        end = max(n["t"]+n.get("l",0) for n in notes)
        require(not media or end <= inst["ms"], f"Note past audio: {song}{suffix} {difficulty}")
        row = dict(notes=len(notes), lastHoldMs=round(end, 3))
        if media:
            row["transients"] = {}
            for path, (role, delay) in voices.items():
                starts = [n["t"] for n in notes if (n["d"] < 4) == (role == "player")
                          and n.get("k") != "non_scoreable"]
                row["transients"][role] = onset_check(media[path][1], starts, delay)
        result["charts"][difficulty] = row
    return result


def verify_diner(root):
    game = root / "gameplay"
    stage = game / "stages/sserafim"
    chart = json.loads((game / "songs/spaghetti/spaghetti-chart.json").read_bytes())
    data = json.loads((stage / "sserafim.json").read_bytes())
    props = {p["name"] for p in data["props"]}
    needed = {"truck","truckDoor","solidCover","backLightWhite","backLightColor","truckLight1","truckLight2",
              "frontStool","burgerCutscene","backTables","backTablesCutscene","backStools"}
    require(not needed-props, "Missing diner props " + str(needed-props))
    cast = {}
    indices = {}

    def index(path):
        if path not in indices:
            indices[path] = animate_index(json.loads((path/"Animation.json").read_bytes()))
            pages = list(path.glob("spritemap*.json"))
            require(pages and all(p.with_suffix(".png").is_file() for p in pages), f"Missing page {path.name}")
        return indices[path]

    for path in sorted((game/"characters").glob("sserafim-*/sserafim-*.json")):
        actor = json.loads(path.read_bytes())
        clips = set()
        for a in actor["animations"]:
            atlas = index(root / a.get("assetPath",actor["assetPath"]))
            check_animate(atlas, dict(name=a["prefix"], atlasAnimType=a.get("animType","framelabel"),
                                      indices=a.get("frameIndices",[])))
            require(a["name"] not in clips, "Duplicate clip in "+path.name)
            clips.add(a["name"])
        cast[path.stem] = clips
    require(len(cast)==6 and {"doorclosed","kick1","kick2","idle"} <= cast["sserafim-yunjin"], "Door clips")
    require({"danceLeft-beautiful","danceRight-beautiful"} <= cast["sserafim-gf"], "GF dance")
    for direction in ("LEFT","UP","DOWN","RIGHT"):
        for suffix in ("-bf1","-bf2","miss-bf2","-joint","miss-joint"):
            require("sing"+direction+suffix in cast["sserafim-sakura"], "Sakura "+direction+suffix)
        for suffix in ("-beautiful","miss-beautiful"):
            require("sing"+direction+suffix in cast["sserafim-gf"], "GF "+direction+suffix)
    for name in ("gf-get-up","bf-get-up"):
        require({"static","getup"} <= set(index(stage/"cutscene"/name)["labels"]), "Missing get-up clip")
    intro = index(stage/"cutscene/cutscene-main")
    require(max(intro["symbols"].values()) >= 563, "Intro transition outside timeline")

    lip_counts = {}
    for actor, suffix, marker in (("sakura","","mouth edit"),("yunjin","-yunjin","mouth yunjin")):
        folder = stage/("sserafim-lipsync"+suffix)
        name = "sserafim-"+actor
        require(marker in index(game/"characters"/name/name)["symbols"], "Missing mouth marker")
        raw = json.loads((folder/"Animation.json").read_bytes())
        atlas = json.loads((folder/"spritemap1.json").read_bytes())
        pieces = {s["SPRITE"]["name"] for s in atlas["ATLAS"]["SPRITES"] if not s["SPRITE"]["rotated"]}
        items = {s["SN"]:s["TL"]["L"][0]["FR"] for s in raw["SD"]["S"]}
        cursor = 0
        for f in items["lip sync all"]:
            require(cursor == f["I"] and f["DU"]>0, "Invalid lip timing")
            cursor += f["DU"]
            step = f["E"][0]["SI"]
            part = items[step["SN"]][step["FF"]]["E"][0]
            if "SI" in part:
                part = items[part["SI"]["SN"]][0]["E"][0]
            require(part["ASI"]["N"] in pieces and len(step["MX"]) == 6, "Missing mouth sprite")
        lip_counts[actor] = dict(frames=cursor, keys=len(items["lip sync all"]))

    stage_text = (BASE/"source/states/stages/DinerStage.hx").read_text(encoding="utf-8")
    handlers = set(re.findall(r"case '(sserafim\w+)'", stage_text))
    counts, custom = Counter(), Counter()
    switches = {"Kick":[], "Beautiful":[]}
    previous = -1
    for event in chart["events"]:
        kind, at, v = event["e"], event["t"], event["v"]
        counts[kind] += 1
        require(number(at) and at >= previous, "Out-of-order event")
        previous = at
        if kind == "CustomEvent":
            name = v["name"]
            require(name in handlers, "Unhandled cue " + name)
            custom[name] += 1
            params = {p["name"]:p["value"] for p in v.get("params",[])}
            require(len(params) == len(v.get("params",[])), "Duplicate parameter")
            if name in ("sserafimSing","sserafimShow"):
                sing = name.endswith("Sing")
                flags = [x.strip() for x in params["singing" if sing else "visible"].split(",")]
                require(len(flags)==(6 if sing else 5) and set(flags)<={"true","false"}, "Actor mask")
            elif name == "sserafimPulseLights":
                require(params["enabled"] in ("true","false"), "Invalid light switch")
                if "colors" in params:
                    for color in params["colors"].split(","):
                        require(re.fullmatch("0x[0-9A-Fa-f]{8}",color.strip()), "Invalid pulse color")
                    for key in ("durations","intensities"):
                        require(all(0 <= float(value) <= 5 for value in params[key].split(",")), "Light range")
            elif name in ("sserafimDark","sserafimLights"):
                require(0 <= float(params["amount"]) <= 1, "Light strength")
            elif name in ("sserafimFlash","sserafimGuitarVibration"):
                require(0 < float(params["duration"]) <= 5, "Effect duration")
            elif name == "sserafimCover":
                require(params["visible"] in ("true","false"), "Cover switch")
            elif name == "sserafimKick":
                switches["Kick"].append(params["final"])
            elif name == "sserafimBeautiful":
                switches["Beautiful"].append(params["beautiful"])
        elif kind == "SetHealthIcon":
            name = v["id"]
            require(v["char"] in (0,1) and (game/"characters"/name/f"icon-{name}.png").is_file(), "Missing icon")
        elif kind == "ZoomCamera":
            require(v["mode"] == "stage" and v["zoom"]>0, "Invalid zoom")
        elif kind == "FocusCamera":
            require(v["char"] in (-1,0,1,2) and all(number(v[k]) for k in ("x","y")), "Invalid focus")
        elif kind == "SetCameraBop":
            require(all(number(v[k]) and v[k]>=0 for k in ("rate","intensity","offset")), "Camera bop")
        else:
            raise ValueError(f"Unknown event {kind}")
        require(v.get("duration",0) >= 0 and v.get("ease") in
                (None,"CLASSIC","INSTANT","linear","expo","circ","sine","cube"), "Event timing")
    require(set(custom) == handlers and switches == {"Kick":["false","true"],"Beautiful":["true","false"]},
            "Unexpected diner transitions")
    return dict(events=dict(counts), custom=dict(custom), clips={k:len(v) for k,v in cast.items()},
                mouthTimelines=lip_counts, endMs=previous)


def inspect(root, audio=False):
    entries = release_files()
    root = root.resolve(strict=True)
    for name, spec in entries.items():
        file = (root / name).resolve(strict=True)
        require(file.is_relative_to(root) and matches(file, spec), "Different asset: " + name)
    levels, songs, stages, runs = audit(root, entries)
    tracks = sorted(p for p in entries if re.fullmatch(r"gameplay/songs/[^/]+/(?:Voices|Inst)[^/]*\.ogg", p))
    media = {}
    if audio:
        with ThreadPoolExecutor(3) as pool:
            media = dict(zip(tracks, pool.map(decode, (root / p for p in tracks))))
    mixes = [mix_report(root, entries, media, *line) for line in catalog(entries)]
    voices = {path for mix in mixes for path in mix["voices"]}
    used = voices | {m["inst"] for m in mixes}
    return dict(diner=verify_diner(root), assets=len(entries), levels=len(levels), songs=len(songs), stages=len(stages), playlists=len(runs),
                charts=sum(len(m["charts"]) for m in mixes), variants=len(mixes),
                selectedVoices=len(voices), otherAudio=sorted(set(tracks)-used),
                media={path: item[0] for path,item in media.items()}, mixes=mixes)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", nargs="?", type=Path, default=BASE/"example_mods/Preview5")
    parser.add_argument("--audio", action="store_true", help="Full decode and transient checks (FFmpeg, ffprobe, NumPy)")
    parser.add_argument("--report", type=Path, help="Private JSON summary, no audio or chart data")
    args = parser.parse_args()
    result = inspect(args.root, args.audio)
    print({k:v for k,v in result.items() if k not in ("media","mixes")})
    print(f"{len(result['media'])} tracks decoded. Transient peaks are advisory. Runtime sync untested.")
    if args.report:
        args.report.write_text(json.dumps(result, indent=2)+"\n", encoding="utf-8")


if __name__ == "__main__":
    main()

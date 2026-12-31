#!/usr/bin/env python3
"""Read-only inventory of CNE script entry points. Never load a mod or its DLLs."""
import argparse
from collections import Counter
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
CNE = ROOT / "source/backend/codename"
EXTS = {".hx", ".hscript", ".hxc", ".hxs", ".hsc", ".hsx", ".pack"}
SEP = "________PACKSEP________"
TOKEN = re.compile(r"""//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|~/(?:\\.|[^/\\\n])*/[a-z]*|[a-zA-Z_]\w*|[^\s]""")
CALLBACK = re.compile(r"(?:on[A-Z]\w*|(?:pre|post)+(?:[A-Z]\w*)|create|destroy|update|stepHit|beatHit|focusLost|focusGained|sectionHit)$")


def decode(path):
    code = path.read_text(encoding="utf-8-sig")
    if path.suffix.lower() == ".pack" and SEP in code:
        name, code, *_ = code.split(SEP, 2)
        if Path(name.strip()).suffix.lower() not in EXTS - {".pack"}:
            raise ValueError("unsupported packed language")
    return code


def tokens(code):
    return [t for t in TOKEN.findall(code) if not t.startswith(("//", "/*"))]


def literal(token):
    if len(token) > 1 and token[0] in "'\"" and token[0] == token[-1] and "$" not in token:
        return token[1:-1]
    return None


def engine_names():
    compat = (CNE / "CodenameCompat.hx").read_text()
    events = set(re.findall(r"case\s+'([^']+)'\s*:", compat.split("function dispatchEvent(", 1)[1]))
    sources = [CNE / (name + ".hx") for name in (
        "CodenameScripting", "CodenameScript", "CodenameScriptPack", "CodenameCompat", "CodenameStage")]
    sources += [ROOT / "source/states/PlayState.hx", ROOT / "source/backend/MusicBeatState.hx"]
    return events, {literal(t) for path in sources for t in tokens(path.read_text()) if literal(t)}


def event_name(ts, start):
    # Only accept a literal on the outer object, never inside params or a call.
    if ts[start:start + 2] != ["(", "{"]:
        return None
    depth = 1
    for i in range(start + 2, len(ts)):
        t = ts[i]
        if t in "([{":
            depth += 1
        elif t in ")]}":
            depth -= 1
            if depth <= 0:
                break
        elif depth == 1 and (t == "name" or literal(t) == "name") and ts[i + 1] == ":" and ts[i + 3] in (",", "}"):
            return literal(ts[i + 2])
    return None


def audit(folder):
    builtins, hooks = engine_names()
    callbacks, events, languages = Counter(), Counter(), Counter()
    user_calls, shaders, scripts, warnings = set(), [], [], []
    shader_refs, imports = set(), set()
    for path in sorted(folder.rglob("*")):
        ext = path.suffix.lower()
        if path.is_symlink() or not path.is_file() or ext not in EXTS | {".frag", ".vert", ".lua", ".sscript"}:
            continue
        key = path.relative_to(folder).as_posix()
        languages[ext] += 1
        if ext in {".lua", ".sscript"}:
            continue
        try:
            ts = tokens(decode(path)) + [""] * 5
        except (OSError, ValueError) as err:
            warnings.append(f"{key}: {err}")
            continue
        if ext in {".frag", ".vert"}:
            shaders.append(key)
            entry_points = {"main"} | {ts[i+2] for i in range(len(ts)-3)
                                      if ts[i:i+2] == ["#", "define"] and ts[i+3] == "main"}
            if not any(ts[i] == "void" and ts[i+1] in entry_points and ts[i+2] == "(" for i in range(len(ts)-2)):
                warnings.append(f"{key}: no literal void main")
            continue
        scripts.append(key)
        local, depth = Counter(), 0
        for i, t in enumerate(ts):
            if t == "{":
                depth += 1
            elif t == "}":
                depth -= 1
            elif t == "function" and depth == 0 and CALLBACK.fullmatch(ts[i+1]):
                local[ts[i+1]] += 1
            elif t == "executeEvent" and ts[i+1] == "(" and (i == 0 or ts[i-1] != "function"):
                events[event_name(ts, i+1) or "<dynamic>"] += 1
            elif ts[i:i+4] == ["scripts", ".", "call", "("] and literal(ts[i+4]):
                user_calls.add(literal(ts[i+4]))
            elif t == "CustomShader" and ts[i+1] == "(" and literal(ts[i+2]):
                shader_refs.add(literal(ts[i+2]))
            elif t == "import":
                parts = []
                for item in ts[i+1:]:
                    if item in (";", "as", "import", "function", "var", "{"):
                        break
                    parts.append(item)
                if parts:
                    imports.add("".join(parts))
        if depth:
            warnings.append(f"{key}: unbalanced braces or conditional source")
        for name, count in sorted(local.items()):
            if count > 1:
                warnings.append(f"{key}: {count} definitions of {name}")
        callbacks.update(local)
    shader_keys = {p.lower().split("shaders/")[-1].rsplit(".", 1)[0].removesuffix(".gles") for p in shaders}
    bundled, unresolved = [], []
    for name in sorted(shader_refs):
        key = re.sub(r"\.(?:frag|vert)$", "", name.replace("\\", "/").split("shaders/")[-1])
        if key.lower() in shader_keys:
            continue
        if key and not any(p in ("", ".", "..") or ":" in p for p in key.split("/")) and any(
                (ROOT / "assets/shaders" / (key + suffix)).is_file() for suffix in (".frag", ".vert")):
            bundled.append(name)
        else:
            unresolved.append(name)
    return dict(scriptCount=len(scripts), shaderCount=len(shaders), extensions=dict(languages),
                callbacks=dict(sorted(callbacks.items())), scriptCalls=sorted(user_calls),
                unrecognizedCallbacks=sorted(set(callbacks) - hooks - user_calls),
                executeEvent=dict(sorted(events.items())), noBuiltinCase=sorted(set(events) - builtins),
                imports=sorted(imports), shaderReferences=sorted(shader_refs),
                bundledShaders=bundled, unresolvedShaders=unresolved,
                warnings=warnings)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--strict", action="store_true", help="exit 1 for issues requiring manual review")
    args = parser.parse_args()
    if not args.folder.is_dir():
        parser.error("mod directory required")
    report = audit(args.folder)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    if args.strict and (not report["scriptCount"] or any(report[k] for k in (
            "warnings", "noBuiltinCase", "unrecognizedCallbacks", "unresolvedShaders"))):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

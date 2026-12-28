#!/usr/bin/env python3
"""Read-only release evidence checker. Never starts Haxe, a native compiler, CI or publishing."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
GATES = {
    "source_regressions": "Complete regression suite on the exact candidate revision",
    "windows_x64": "Verified Windows x64 distribution (EXE, DLLs, resources)",
    "android_arm64": "Verified signed ARM64 APK",
    "android_armv7": "Verified signed ARMv7 APK",
    "android_universal": "Verified signed Universal APK",
    "windows_smoke": "Windows launch, gameplay, pause, restart, save and exit",
    "android_smoke": "Physical-device launch, input, focus, pause, resume and storage",
    "rhythm_timing": "Scoring, holds, synchronization and frame/input timing",
    "mod_compatibility": "Psych, Codename and V-Slice reference mod tests",
    "preview_content": "Local Preview 5 packs, mixes, campaigns, events and fallback",
    "editor_roundtrip": "Editors, import, export, backup and reopen (desktop/mobile)",
    "graphics_stability": "Shader/3D checks, frame pacing and repeated transitions",
    "save_migration": "Save and upgrade/signing compatibility",
    "rights_and_notices": "Rights and required notices for the chosen distribution",
    "release_package_review": "Owner review of version, release notes, hashes and packages",
}
ARTIFACT_GATES = {
    "windows_x64": ".zip",
    "android_arm64": ".apk",
    "android_armv7": ".apk",
    "android_universal": ".apk",
}
SHA1 = re.compile(r"[0-9a-f]{40}")
SHA256 = re.compile(r"[0-9a-f]{64}")
VERSION = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+")


def read_json(path: Path):
    with path.open(encoding="utf-8-sig") as file:
        return json.load(file)


def string_constant(text: str, name: str) -> str:
    match = re.search(r"\b" + re.escape(name) + r"\s*:\s*String\s*=\s*['\"]([^'\"]+)['\"]\s*;", text)
    if not match:
        raise ValueError(f"Missing string constant {name}")
    return match.group(1)


def int_constant(text: str, name: str) -> int:
    match = re.search(r"\b" + re.escape(name) + r"\s*:\s*Int\s*=\s*([0-9]+)\s*;", text)
    if not match:
        raise ValueError(f"Missing integer constant {name}")
    return int(match.group(1))


def check_identity(root: Path) -> tuple[dict, list[str]]:
    """Project.xml is authoritative; mirrors must agree, not silently override it."""
    errors: list[str] = []
    project = ET.parse(root / "Project.xml")
    app = project.find("app")
    meta = project.find(".//meta[@build-number]")
    if app is None or meta is None:
        raise ValueError("Missing canonical app or build number in Project.xml")
    version = app.get("version", "")
    build = int(meta.get("build-number", "0"))
    package = app.get("packageName", "")
    engine = (root / "source/backend/EngineInfo.hx").read_text(encoding="utf-8")
    installer = read_json(root / "Serein_Dual_Platform_Installer/VERSIONS.json")
    candidate = read_json(root / "docs/release-candidate.json")
    identity = {"version": version, "build": build, "package": package,
                "channel": string_constant(engine, "RELEASE_CHANNEL")}
    if not VERSION.fullmatch(version) or build <= 0 or app.get("file") != "SereinEngine" or not package:
        errors.append("Invalid canonical application identity")
    if version != string_constant(engine, "APP_VERSION") or build != int_constant(engine, "BUILD_NUMBER"):
        errors.append("EngineInfo version/build differs from Project.xml")
    if not isinstance(installer, dict) or not isinstance(installer.get("project"), str) or not re.search(
            r"(?<![0-9.])" + re.escape(version) + r"(?![0-9.])", installer["project"]):
        errors.append("Installer version differs from Project.xml")
    if version != (root / "docs/release-version.txt").read_text(encoding="utf-8").strip():
        errors.append("Candidate release-version.txt differs from Project.xml")
    if not isinstance(candidate, dict) or candidate.get("schema") != 1:
        errors.append("Invalid release-candidate metadata")
    else:
        for key, value in identity.items():
            if candidate.get(key) != value:
                errors.append(f"Candidate metadata mismatch: {key}")
        if candidate.get("stable_update_branch") != "main" or "/refs/heads/main/docs/" not in engine:
            errors.append("Stable update metadata must not refer to a development branch")
        if identity["channel"] != "candidate":
            errors.append("This pre-release checker expects a candidate source channel")
        for key in ("native_build_verified", "device_acceptance_verified", "published"):
            if candidate.get(key) is not False:
                errors.append(f"Candidate source metadata must not pre-claim {key}")
    return identity, errors


def checkout_state(root: Path) -> tuple[str | None, bool, list[str]]:
    """Only reads local Git state. No fetch/push or subprocess compilation."""
    try:
        revision = subprocess.run(
            ["git", "-C", str(root), "rev-parse", "HEAD"], capture_output=True,
            text=True, check=True, timeout=10).stdout.strip()
        status = subprocess.run(
            ["git", "-C", str(root), "status", "--porcelain", "--untracked-files=normal"],
            capture_output=True, text=True, check=True, timeout=10).stdout.strip()
        if not SHA1.fullmatch(revision):
            return None, False, ["Unrecognized Git revision"]
        return revision, not bool(status), [] if not status else ["Checkout contains uncommitted or untracked files"]
    except (OSError, subprocess.SubprocessError):
        return None, False, ["Actual Git checkout revision could not be verified"]


def blank_gates() -> dict:
    return {key: {"description": value, "status": "not_run"} for key, value in GATES.items()}


def check_artifact(item: dict, extension: str, directory: Path | None) -> tuple[str | None, str | None]:
    artifact = item.get("artifact")
    if not isinstance(artifact, dict) or directory is None:
        return "A locally verified artifact and --artifact-dir are required", None
    name = artifact.get("file")
    expected = artifact.get("sha256")
    if not isinstance(name, str) or not name or "\\" in name or ":" in name or "\x00" in name:
        return "Invalid artifact path", None
    relative = Path(name)
    if relative.is_absolute() or any(part in ("", ".", "..") for part in name.split("/")):
        return "Artifact path must stay inside --artifact-dir", None
    if relative.suffix.lower() != extension or not isinstance(expected, str) or not SHA256.fullmatch(expected):
        return f"Expected a {extension} file with a lowercase SHA-256 digest", None
    try:
        root = directory.resolve(strict=True)
        path = (root / relative).resolve(strict=True)
        if not path.is_relative_to(root) or not path.is_file() or path.stat().st_size <= 0:
            return "Artifact missing, empty or outside --artifact-dir", None
        digest = hashlib.sha256()
        with path.open("rb") as file:
            for chunk in iter(lambda: file.read(1024 * 1024), b""):
                digest.update(chunk)
        if digest.hexdigest() != expected:
            return "Artifact SHA-256 mismatch", None
        return None, expected
    except (OSError, ValueError, RuntimeError) as error:
        return f"Cannot verify artifact: {type(error).__name__}", None


def verify_evidence(identity: dict, revision: str | None, evidence, artifact_dir: Path | None) -> tuple[dict, list[str]]:
    gates = blank_gates()
    if evidence is None:
        return gates, []
    if not isinstance(evidence, dict) or evidence.get("schema") != 1:
        return gates, ["Invalid evidence schema"]
    if not isinstance(revision, str) or not SHA1.fullmatch(revision) or evidence.get("revision") != revision:
        return gates, ["Evidence does not match the exact checked-out Git revision"]
    if evidence.get("version") != identity["version"] or evidence.get("build") != identity["build"]:
        return gates, ["Evidence does not match the candidate version/build"]
    checks = evidence.get("checks")
    if not isinstance(checks, dict):
        return gates, ["Evidence checks must be an object"]
    errors = [f"Unknown acceptance gate: {key}" for key in checks if key not in GATES]
    seen_artifacts: dict[str, str] = {}
    for key, gate in gates.items():
        if key not in checks:
            continue
        item = checks[key]
        if not isinstance(item, dict) or item.get("status") not in ("not_run", "blocked", "fail", "pass"):
            gate["status"] = "invalid"
            errors.append(f"{key}: invalid status")
            continue
        status = item["status"]
        if status != "pass":
            gate["status"] = status
            continue
        required = ("reference", "environment", "result")
        if any(not isinstance(item.get(field), str) or not item[field].strip() for field in required):
            gate["status"] = "invalid"
            errors.append(f"{key}: passing records need reference, environment and result")
            continue
        if key in ARTIFACT_GATES:
            error, digest = check_artifact(item, ARTIFACT_GATES[key], artifact_dir)
            if error or digest in seen_artifacts:
                gate["status"] = "invalid"
                errors.append(f"{key}: {error or 'same artifact reused for '+seen_artifacts[digest]}")
                continue
            seen_artifacts[digest] = key
        gate["status"] = "pass"
        gate["reference"] = item["reference"]
    return gates, errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-only", action="store_true", help="Only check identity mirrors; not acceptance")
    parser.add_argument("--evidence", type=Path, help="Local revision-bound acceptance evidence JSON")
    parser.add_argument("--artifact-dir", type=Path, help="Directory holding the exact build artifacts")
    parser.add_argument("--json", action="store_true", help="Emit JSON instead of human-readable results")
    args = parser.parse_args()
    try:
        identity, errors = check_identity(ROOT)
        if args.source_only:
            if args.evidence or args.artifact_dir:
                parser.error("--source-only does not accept evidence or artifacts")
            result = {"identity": identity, "source_identity_ok": not errors,
                      "release_ready_for_owner_review": False, "errors": errors,
                      "note": "No compile, runtime or distribution acceptance was performed."}
            if args.json:
                print(json.dumps(result, indent=2))
            else:
                print(f"Serein {identity['version']} build {identity['build']} - source identity")
                print("PASS" if not errors else "\n".join(errors))
                print(result["note"])
            return int(bool(errors))
        revision, clean, git_errors = checkout_state(ROOT)
        evidence = read_json(args.evidence) if args.evidence else None
        gates, evidence_errors = verify_evidence(identity, revision, evidence, args.artifact_dir)
        errors += git_errors + evidence_errors
        passed = sum(gate["status"] == "pass" for gate in gates.values())
        ready = clean and not errors and passed == len(gates)
        result = {"identity": identity, "revision": revision, "gates": gates,
                  "passed": passed, "total": len(gates), "errors": errors,
                  "release_ready_for_owner_review": ready,
                  "note": "Evidence consistency only; no build, CI, upload or publication is started."}
        if args.json:
            print(json.dumps(result, indent=2))
        else:
            print(f"Serein {identity['version']} build {identity['build']} | {revision or 'unverified revision'}")
            for key, gate in gates.items():
                print(f"{gate['status'].upper():8} {key}: {gate['description']}")
            for error in errors:
                print("ERROR", error)
            print(f"{passed}/{len(gates)} acceptance records validated; " +
                  ("ready for owner review" if ready else "release blocked"))
            print(result["note"])
        return 0 if ready else 1
    except (OSError, ValueError, KeyError, TypeError, ET.ParseError) as error:
        print(f"Release readiness check failed: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())

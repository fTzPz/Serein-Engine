# Release candidate acceptance — Serein 2.0.4

**Build 20014 · channel candidate · not published.** Windows and Android test builds are authorized. Publication requires a separate decision. CI results and physical-device acceptance must be recorded separately.

## New editor: Chart Doctor

Open Editors → Chart Doctor, choose a local JSON chart, review the issues page-by-page, and export a JSON diagnostic report. The source chart remains unchanged. It can inspect sectioned Serein/Psych, flat Psych v2 and V-Slice difficulty maps. It checks malformed note fields, lanes, time, hold duration, timing, event structure, duplicate starts and overlapping sustains within a playable lane/difficulty; V-Slice may need additional metadata for complete verification. Unsupported formats should be converted first. Input and report limits protect the editor from oversized files. It does not repair charts, validate audio synchronization or guarantee gameplay parity.

The converter now uses the editor-owned picker, including Android Storage Access Framework where available. Confirm that file selection, cancellation, navigation, ZIP save and re-opening work on both platforms during acceptance.

## Source-only checks

From the repository root:

```sh
python3 tools/check_serein_source.py
python3 tools/release_readiness.py --source-only
python3 tools/test_release_readiness.py
python3 tools/test_release_source_contracts.py
python3 tools/test_apk_variants.py
```

These do not compile. Content warnings must be investigated (path coverage, byte differences, missing sets and videos); differing bytes alone do not prove bad audio. Do not retrieve, replace or redistribute game assets without authorization. For native verification, push a source change to `work/serein-release-candidate` with `[build serein]` in the commit message or manually dispatch both workflows on this branch. The candidate uses test signing for Android. It does not publish releases or supply production signing credentials.

## Acceptance evidence

Use a clean checkout of the exact candidate revision. Store a copy of [release-evidence.example.json](release-evidence.example.json) outside the checkout, set the real revision, version and build, and record each result against actual logs, environment and test observations. For the four artifact gates, record the path relative to the local artifact directory plus SHA-256 of the exact ZIP/APK. The checks are:

| Gate | Required evidence |
| --- | --- |
| Source regressions | Complete suite with actual source revision and results |
| Windows x64 | Verified release ZIP, executable, DLLs and resources |
| Android ARM64, ARMv7, Universal | Three distinct signed APKs, matching native library digests, expected ABIs and signer |
| Windows smoke | Launch, gameplay, pause, restart, save, exit |
| Android smoke | Physical-device input, multitouch, focus, lifecycle, storage |
| Rhythm timing | Scoring, holds, synchronization, frame/input timing |
| Mod compatibility | Psych, Codename and V-Slice reference fixtures |
| Preview content | Local packs, mixes, campaigns, events and fallback |
| Editor round-trip | Import/export, backup and reopen, desktop and mobile |
| Graphics stability | Shaders, 3D, frame pacing and transitions |
| Save migration | Existing saves, package upgrade and signing continuity |
| Rights and notices | Distribution permission and required license notices |
| Release package review | Owner's approval of actual packages, notes and hashes |

The three Android gates are separate, bringing the total to 15. Example command using actual evidence and files:

```sh
python3 tools/release_readiness.py --evidence /path/to/evidence.json --artifact-dir /path/to/packages
```

The checker verifies evidence shape, revision/version/build, clean checkout and local artifact hashes; passing means **ready for owner review**, not independently proven gameplay or automatic permission to publish. Never mark an unperformed check as passed. No source checker can substitute for real device testing.

## Promotion and account migration

Keep the candidate separate from the stable update channel. The update URLs in EngineInfo now point to stable metadata under the repository's main branch. That path may be absent until the owner approves a real release; do not advertise the candidate as stable. Publish version/notes and signed artifacts only after acceptance. If promotion changes distributable source, rerun applicable checks on the actual distribution revision. On repository transfer, update the centralized repository slug and any remaining workflow/docs links, preserve package ID and signing continuity, and verify the stable update endpoint. Never copy secrets or signing keys into source control.

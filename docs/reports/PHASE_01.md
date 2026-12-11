# Phase 1 — Repository & Source Import

Date: 2026-12-11. Status: **in progress; archive recovery complete, remote source import pending**.

## Completed

- Preserved the existing private repository, main/develop branches and documentation history.
- Downloaded both provided ZIPs locally and matched their exact sizes, SHA-256 and MD5 values against Drive metadata.
- Created and fingerprinted a separate backup of the damaged source ZIP.
- Inspected all paths and all 3880 source entries; preserved 3760 originally healthy files.
- Diagnosed 118 missing local headers and two CRC-failing OGG files, including large zero-filled payload regions.
- Exercised central-directory reconstruction, 7-Zip, Info-ZIP zip -FF, raw extraction and audio salvage.
- Restored all 120 contents using documented size/CRC-matching donors, including verified CRLF restoration for text.
- Produced a separate recovered source ZIP and extracted tree. All 3880 entries pass Python and independent 7-Zip checks; originally healthy files are unchanged.
- Preserved native libraries, source licenses, donor licenses, provenance, difference intervals and raw validation logs.
- Continued source intake and ran actual content/helper checks without changing engine behavior.

Recovered archive SHA-256: `b6db31c40a38057bdcce519ad6945e890e510a2889e590c9fc6de26855a4bbbf`.

## Files and findings

The original source ZIP remains unchanged. The recovered copy changes 118 local-header intervals and 120 payload intervals only. See the [complete recovery report](../../RECOVERY_REPORT.md) for all 120 paths, sizes, types and donors. Maintained English documentation and ROADMAP were updated; no engine function was replaced with a stub.

The library ZIP is a native binary/plugin kit, not a complete Haxelib cache. The source identifies Plus Engine 1.3/Psych lineage, Lua/HScript integration, modding, shaders and multiple editors. Old build wrappers contain dependency/path inconsistencies that require review.

## Actual checks

| Check | Result |
| --- | --- |
| Source/backup fingerprints | Match |
| Original source ZIP | FAIL: 120 damaged entries |
| Header-only reconstruction | Still FAIL: 120 CRC errors |
| zip -FF output | Command exited 0; independent test still failed and 118 entries were omitted |
| Recovered source ZIP | PASS: Python and 7-Zip, all 3880 entries |
| Native-library ZIP | PASS: all 224 entries |
| Complete recovered OGG decoding | Both initially CRC-failing OGG files decode completely with FFmpeg exit 0 and no diagnostics |
| Production startup/script-diagnostics helper checks | 14 passed; game not launched |
| Content/conversion unit tests | 5 passed, 1 skipped |
| Raw static content audit | Exit 1; 18 error-level findings reviewed as grouped-stage false positives; 65 warnings remain |
| Full Windows x64 compilation | NOT ATTEMPTED |
| Interactive game tests | NOT RUN |

## Repository state

- [Private repository](https://github.com/fTzPz/Serein-Engine).
- [main](https://github.com/fTzPz/Serein-Engine/tree/main) and [develop](https://github.com/fTzPz/Serein-Engine/tree/develop).
- Existing setup commits: [2f8f5f6](https://github.com/fTzPz/Serein-Engine/commit/2f8f5f6fb42f129c8fe089de2ccc6dcef4da6b23), [c1f43e5](https://github.com/fTzPz/Serein-Engine/commit/c1f43e5eaa46be642d73781436e60e18343c9b05), [191ce81](https://github.com/fTzPz/Serein-Engine/commit/191ce8135ff553b9f62f1a839da1f8f410007bb0).

The full recovered source is local and has not been pushed. Git/GitHub CLI authentication is still missing; the device flow expired. No force push, visibility change, paid action or release publication occurred.

## Next

Authenticate local Git, import the reviewed recovered project while retaining original files and existing documentation/history, then finish the full source audit and exact native dependency configuration. No substantial feature work begins before a stable original Windows build. The next release version remains unassigned.

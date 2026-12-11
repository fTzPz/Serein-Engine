# Phase 1 — Repository & Source Import

Date: 2026-12-11. Status: **complete for repository/source intake**. Native compilation and runtime validation remain later-phase work.

## Completed work

- Preserved the private repository, main/develop branches and all previous documentation commits.
- Downloaded both provided ZIPs locally and matched exact sizes, SHA-256 and MD5 values against Drive metadata.
- Preserved the damaged ZIP, a verified backup and all 3760 originally healthy files.
- Reconstructed all 120 damaged entries with documented donor/size/CRC checks; all 3880 recovered entries pass Python and independent 7-Zip validation.
- Imported the exact 3880-path recovered source tree at [4eb92ba](https://github.com/fTzPz/Serein-Engine/commit/4eb92bafcd3b2275b2d2956da027b83630207fae) on [import/serein-v2.0.1](https://github.com/fTzPz/Serein-Engine/tree/import/serein-v2.0.1).
- Fetched the remote GitHub tree and verified every source/resource Git blob against validated local bytes; the API tree was not truncated.
- Integrated source and maintained English documentation in develop, preserving the original README separately.
- Preserved all 224 native-library payloads under third_party/native/v2.0.1/. Two Android binaries above the GitHub file limit use lossless gzip storage and a SHA-256-checked restoration tool; Windows files are unchanged.
- Retained original/donor licenses and provenance; a preliminary secret-marker scan found no matches. Full licensing/source review continues in Phase 2.

## Changed files

The import adds the full original source/resource tree, build scripts, vendored sources and included notices. Development integration adds native-kit files, provenance manifests, .gitignore/.gitattributes and maintained documentation. Original code is not rewritten or stubbed. The original root README remains byte-identical at docs/upstream/README.imported-v2.0.1.md and at its original path on the import branch.

## Problems discovered and resolved

The connector's 256 MiB limit was bypassed with a local gdown download. Source ZIP corruption was fully reconstructed under original size/CRC criteria. Local Git authentication is now working. A README merge conflict was resolved by retaining both the original and maintained documents.

GitHub rejected two Android binaries above its 100 MiB file limit; lossless gzip storage preserves them without Git LFS or paid storage. Old setup wrappers disagree with the dependency lockfile. MSVC/Windows SDK are not installed on this host. The supplied native kit does not contain Haxelib sources, and complete native-binary licensing needs the dependency/release audit. These remain open follow-up tasks.

## Actual checks

| Check | Result |
| --- | --- |
| Original and backup SHA-256 | Match, unchanged |
| Original source ZIP | 120 damaged entries, retained as evidence |
| Recovered source ZIP | All 3880 entries pass Python/7-Zip |
| Remote original-source tree | All 3880 Git blobs match validated source bytes |
| Supplied native kit | All 224 entry CRCs/SHA-256 checked; all 210 Windows PE binaries identify as AMD64 |
| Complete recovered OGG decoding | Both initially damaged complete OGG files decode without diagnostics |
| Startup/script-diagnostics helper checks | 14 passed; game not launched |
| Content/conversion tests | 5 passed, 1 skipped |
| Static content audit | Raw exit 1; all 18 error-level stage findings reviewed as grouped-case false positives; 65 warnings remain |
| Original-source whitespace check | Reports upstream whitespace; retained without reformatting original files |
| Full Windows x64 game compilation | NOT ATTEMPTED |
| Interactive game tests | NOT RUN |

The recovery does not prove a pre-damage SHA-256 identity that is unavailable; the manifest records donor hashes, reconstructed hashes and original CRC/size evidence.

## Branches and next stage

- [main](https://github.com/fTzPz/Serein-Engine/tree/main): unchanged until baseline verification.
- [develop](https://github.com/fTzPz/Serein-Engine/tree/develop): working source/documentation/native-kit integration.
- [Preserved input branch](https://github.com/fTzPz/Serein-Engine/tree/import/serein-v2.0.1): exact recovered archive paths and bytes.

Next: Phase 2 full source audit, reconcile build/setup discrepancies, restore exact dependencies and establish the original Windows x64 build before major feature work. The next release version remains unassigned. No force push, public release, visibility change or paid action occurred.

# Roadmap

Updated 2026-12-12. Current phase is **Phase 2, Full Source Audit. Phase 1 repository/source import is complete.**

A separate development branch now exercises native GitHub builds and the requested V-Slice importer improvements. [Source and media checks](https://github.com/fTzPz/Serein-Engine/actions/runs/48879471665) passed with one missing historical provenance test skipped. Full 0.8.9 input verification and interactive device coverage remain open. See [build results](BUILDING.md).

The next release version is not selected. The feature list remains provisional until the original source is audited.

| Phase | Status | Completion evidence |
| --- | --- | --- |
| 1 — Repository & Source Import | Complete | Private repository, preserved input branch, 3880 remotely verified source/resource files, native kit and provenance |
| 2 — Full Source Audit | In progress | Source-backed capability map, architecture, defect findings, compatibility and resource inventory |
| 3 — Dependency Configuration | In progress | Exact compiler, SDK and library versions; repeatable setup and acquisition records |
| 4 — Original Windows Build | In progress | Real Windows x64 build log, executable and asset hashes, successful launch and baseline smoke checks |
| 5 — Bug Fixes & Stability | Not started | Small reviewed fixes, regression evidence, completed baseline test matrix and session stability results |
| 6 — Performance Optimization | Not started | Before/after measurements using fixed charts, settings, hardware and source revisions |
| 7 — Gameplay Improvements | Not started | Agreed scope, retained compatibility and gameplay regression results |
| 8 — Modding Improvements | In progress | Source-confirmed extension points, documented formats and compatibility tests |
| 9 — Editor Improvements | Not started | Existing editor inventory, agreed changes and edit/save/reload validation |
| 10 — UI & UX Improvements | Not started | Agreed design, functional navigation, settings and display-mode checks |
| 11 — Testing & Documentation | Not started | Complete documentation matching the source and recorded results for the release candidate |
| 12 — Release Preparation | Not started | Owner-approved version, reviewed license/resource package, clean Windows x64 build and final verification |

Preparatory documentation does not complete Phase 11.

## Phase 1 checklist

- [x] Check connected GitHub access and identify the account.
- [x] Create and verify a private repository.
- [x] Prepare English documentation and a manual test procedure.
- [x] Obtain both archive URLs or local paths.
- [x] Download or copy the exact original archives and record SHA-256 hashes.
- [x] Inspect archive structure and extract separately without losing original files.
- [x] Identify source, assets, binaries, build manifests, and included dependency copies.
- [x] Review included licenses, notices, and potentially sensitive files.
- [x] Preserve the original ZIP/backup and reconstructed local source/resource provenance.
- [x] Validate the reconstructed ZIP with Python and independent 7-Zip checks.
- [x] Import the reviewed source into GitHub using authenticated local Git.
- [x] Verify development-branch contents and publish an import commit.
- [x] Issue a completed Phase 1 report.

## Gates

No major new features begin before the original Windows x64 build is stable. Performance work requires measurements. Serious architecture changes and the next release version require owner agreement.

Tests may be introduced during earlier phases as evidence becomes available. Do not postpone baseline testing until Phase 11.

## Phase 1 evidence

The exact recovered input is preserved at [4eb92ba](https://github.com/fTzPz/Serein-Engine/commit/4eb92bafcd3b2275b2d2956da027b83630207fae). All 3880 remote source/resource blobs were verified. The development tree preserves the original README separately and includes all 224 supplied native files. Full license/dependency/runtime audits and a real native build remain separate gates.

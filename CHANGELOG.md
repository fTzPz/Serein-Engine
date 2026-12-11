# Changelog

Only completed changes belong in this log. Proposed features are tracked in [ROADMAP.md](ROADMAP.md).

## Unreleased

### V-Slice integration and GitHub builds — 2026-12-12

- Added private Windows x64 and Android ARM build workflows, including runtime checks and diagnostic logs.
- Restored the export's test-song path mapping and checked original hashes without changing recovered binaries.
- Integrated Moonchart with the existing converter. Added shared stem fallback for mixes, alternate instrumental offsets, default speeds and note-type mapping.
- Preserved FNFC difficulty ordering, original mod visibility and separate campaign scores. Registered campaign-specific Hard no-miss achievements.
- Carried whole-beat animation intervals into the character and stage runtime. Extended named and directory script discovery for Iris and Tea.
- Expanded the test suite for conversion, script callbacks, media, chart generation, storage and score isolation. Added a [Russian import guide](docs/VSLICE_RU.md).

### Added — 2026-12-11

- Created the private GitHub repository for Serein Engine.
- Added preparatory English documentation covering build discovery, source preservation, dependencies, architecture, modding, editors, blockers, and testing.
- Added a manual test procedure and a partial Phase 1 progress report.

### Recovery and intake — 2026-12-11

- Downloaded and fingerprinted the original source and native-library ZIPs.
- Preserved the damaged source ZIP and a verified backup.
- Reconstructed all 120 damaged source entries using expected size/CRC checks, documented upstream/local donors and original CRLF endings where required.
- Produced a separate source ZIP passing all 3880 entry CRCs and independent 7-Zip validation; preserved all originally healthy file hashes.
- Recorded source/dependency/editor/modding inventory and actual helper/content checks.

### Repository import — 2026-12-11

- Preserved the exact recovered source on an input branch and verified all 3880 remote blobs.
- Integrated source, documentation and all 224 native files in develop; retained the original README and complete history.
- Added source/native manifests and byte-preserving Git attributes.

### Status

- All recovered source/resources are imported into the private repository; the development integration includes the native kit and provenance.
- No engine behavior has been changed. Full native compilation and interactive game tests have not run.
- Five content/conversion tests and 14 startup-helper checks passed; one provenance test was skipped.
- The next release version is awaiting owner agreement.

Historical upstream changes remain preserved in the original materials and are not represented as newly tested behavior.

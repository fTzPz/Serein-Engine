# Serein Engine

Private development workspace for the supplied Serein Engine v2.0.1, build 20011. The first target remains a verified original Windows x64 build.

## GitHub builds for the V-Slice integration

Each link below shows the result for this branch. Download a build only from a completed packaging step. Interactive gameplay and device performance remain unverified.

[Native Windows x64](https://github.com/fTzPz/Serein-Engine/actions/runs/48879824468) · [Android ARM64 + ARMv7](https://github.com/fTzPz/Serein-Engine/actions/runs/48879824367) · [Source and media checks](https://github.com/fTzPz/Serein-Engine/actions/runs/48879471665) · [Инструкция по импорту на русском](docs/VSLICE_RU.md)

The contribution keeps the existing version identifier 2.0.1 (20011). No separate release or public distribution is planned here. The owner will supply any additional 0.8.9 inputs on a separate branch. The current checks cover the contents already in the repository and test fixtures.

## Import baseline

Both supplied archives have been downloaded and fingerprinted locally. The source ZIP contained 120 damaged entries. All 120 have been reconstructed using expected sizes/CRC values and documented donors. Python and independent 7-Zip checks pass for all 3880 recovered entries; the 3760 originally healthy files remain byte-identical.

The recovered archive SHA-256 is `b6db31c40a38057bdcce519ad6945e890e510a2889e590c9fc6de26855a4bbbf`. An intact pre-damage source SHA-256 manifest is unavailable, so CRC-based restoration is not described as cryptographic proof of identity with an unavailable original.

| Item | Status |
| --- | --- |
| Repository | Private [fTzPz/Serein-Engine](https://github.com/fTzPz/Serein-Engine) |
| Branches | `main` preserved; `develop` contains the working project; `import/serein-v2.0.1` retains the exact recovered input |
| Supplied source identity | Project.xml and EngineInfo declare 2.0.1, build 20011 |
| Source ZIP recovery | All 3880 entries pass CRC; 120 repaired |
| Native kit | 224 exact payloads retained; two oversized Android binaries use verified lossless gzip storage; not a Haxelib cache |
| Source import | All 3880 original source/resource files preserved on `import/serein-v2.0.1`; integrated here with documentation |
| Dependency setup | 19 pinned dependencies restored on GitHub Actions with Haxe 4.3.7 |
| Windows x64 compilation | See the linked workflow above |
| Interactive game tests | Not run |
| Next release version | To be agreed with the owner |

## Documentation

- [Recovery report and complete 120-entry inventory](RECOVERY_REPORT.md)
- [Build status and next steps](BUILDING.md)
- [Contribution rules](CONTRIBUTING.md)
- [Change history](CHANGELOG.md)
- [Roadmap](ROADMAP.md)
- [Source architecture](docs/ARCHITECTURE.md)
- [Modding](docs/MODDING.md)
- [Dependencies](docs/DEPENDENCIES.md)
- [Editors](docs/EDITORS.md)
- [Known issues](docs/KNOWN_ISSUES.md)
- [Manual test procedure and actual checks](docs/TESTING.md)
- [Phase 1 progress report](docs/reports/PHASE_01.md)

The source confirms Lua/HScript integration, mod loaders, shaders and several editors. Their presence does not establish that they work. No large new feature or engine rewrite has begun.

## Preservation

The damaged ZIP, its verified backup, raw damaged payloads, recovery provenance, original source, licenses and historical documentation are preserved. No engine function was replaced with a stub. Keep the repository private; do not assume that the engine's source license also permits public distribution of all game assets.

## Imported project

Source code, game resources, original build scripts, vendored code and original notices are now present. See [import provenance](provenance/IMPORT.md) and the [preserved original README](docs/upstream/README.imported-v2.0.1.md). Phase 1 repository/source import is complete; full source audit and a stable Windows build remain outstanding.

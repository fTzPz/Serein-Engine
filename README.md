# Serein Engine

Private workspace for preserving the original Serein Engine v2.0.1 and obtaining a reproducible Windows x64 build before developing a new version.

**Current state: repository setup only. Original source code, game assets, and an executable have not been imported. This is not a playable distribution.**

## Baseline status

| Item | Status |
| --- | --- |
| GitHub repository | Created as private: [fTzPz/Serein-Engine](https://github.com/fTzPz/Serein-Engine) |
| Development branch | `develop` |
| Two original archives | Awaiting URLs or local paths from the owner |
| Original v2.0.1 identity | Not verified |
| Source and asset inventory | Not performed |
| Dependency versions | Not established |
| Windows x64 compilation | Not attempted |
| Runtime tests | Not run |
| Next release version | To be agreed with the owner |

The requested features are candidates for investigation. Lua, HScript, shaders, mod loading, editor types, and other engine capabilities must be confirmed from the original archives. This documentation does not claim that they already exist.

## First milestone

1. Obtain both original archives, record their origin and SHA-256 hashes, and inspect them before extraction or execution.
2. Preserve their original contents and notices; identify source, resources, dependencies, and any supplied binary.
3. Audit the source and build configuration.
4. Configure the exact dependencies required by the original version.
5. Compile and test the original Windows x64 game.
6. Establish a measured, stable baseline before substantial feature work.

## Documentation

- [Build status and procedure](BUILDING.md)
- [Contribution rules](CONTRIBUTING.md)
- [Change history](CHANGELOG.md)
- [Phased roadmap](ROADMAP.md)
- [Architecture audit](docs/ARCHITECTURE.md)
- [Modding audit](docs/MODDING.md)
- [Dependencies](docs/DEPENDENCIES.md)
- [Editors](docs/EDITORS.md)
- [Known issues and blockers](docs/KNOWN_ISSUES.md)
- [Manual test procedure and results](docs/TESTING.md)
- [Phase 1 progress report](docs/reports/PHASE_01.md)

## Preservation and licensing

Original source files, resources, attribution, and third-party notices must be retained. No replacement project license has been selected before examining the original licenses. Import and redistribution decisions depend on that examination. Repository visibility must remain private.

## Development status

`main` contains an initial status README. `develop` contains the preparatory documentation. No engine implementation has been changed. The next release number has not been selected.

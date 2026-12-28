# Serein Engine

Haxe/OpenFL/HaxeFlixel rhythm-game engine with chart and mod authoring tools, Windows x64 and Android targets.

## Release candidate — 2.0.4 (build 20014)

This branch prepares the next verified distribution; it is **not a stable release**. Project.xml is the authoritative version/build. Psych API compatibility remains 1.0.6. Source checks are distinct from compiling, launching and testing the engine on physical hardware.

- [Release candidate and acceptance checklist](docs/RELEASE_CANDIDATE.md)
- [2.0.4 change history](docs/CHANGELOG-2.0.4.md)
- [Building and actual build status](BUILDING.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Modding](docs/MODDING.md)
- [Editors](docs/EDITORS.md)
- [Dependencies](docs/DEPENDENCIES.md)
- [Known issues](docs/KNOWN_ISSUES.md)
- [Manual test procedure](docs/TESTING.md)
- [Roadmap](ROADMAP.md)
- [Contribution rules](CONTRIBUTING.md)

### Source-only verification

These commands do not start a compiler, native build or CI:

```sh
python3 tools/check_serein_source.py
python3 tools/release_readiness.py --source-only
python3 tools/test_release_readiness.py
python3 tools/test_release_source_contracts.py
python3 tools/test_apk_variants.py
```

Chart Doctor in the editor menu provides read-only chart diagnostics and JSON report export. Native acceptance remains pending.

## Preservation and provenance

The original 2.0.1/build 20011 input, recovery provenance and licenses remain preserved. The recovered ZIP SHA-256 is `b6db31c40a38057bdcce519ad6945e890e510a2889e590c9fc6de26855a4bbbf`; all 3880 entries pass CRC and 120 were repaired. An intact pre-damage SHA-256 manifest is unavailable. See the [recovery report](RECOVERY_REPORT.md), [import provenance](provenance/IMPORT.md), [original README](docs/upstream/README.imported-v2.0.1.md) and [Phase 1 report](docs/reports/PHASE_01.md).

Preserve notices and original assets. Do not assume a source license permits redistribution of every bundled game asset. The owner must approve distribution rights and the release packages before publication.

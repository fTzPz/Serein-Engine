# Known Issues

Updated 2026-12-12. Phase 1 import is complete; full source audit is in progress.

| ID | Finding | Current status |
| --- | --- | --- |
| SETUP-001 | Missing archive locations | Resolved: both supplied files downloaded and fingerprinted |
| RECOVERY-001 | Original source ZIP has 118 unavailable local headers and two CRC-failing OGG entries | All 120 contents reconstructed to original size/CRC criteria; separate recovered ZIP passes all 3880 CRC checks; original and backup retained |
| SETUP-002 | Complete source absent from GitHub | Resolved: all 3880 remote source/resource blobs verified; preserved import branch and working develop integration |
| SETUP-003 | Dependency prescriptions conflict | Open: several old wrappers differ from the 19-package lockfile; native setup needs reconciliation |
| SETUP-004 | CLI access unauthenticated | Resolved: GitHub CLI and local Git authenticated as fTzPz |
| AUDIT-001 | Bundled static auditor reports 18 missing stage renderers | Reviewed false positives: grouped stage cases and class files exist for all 18; raw exit-1 logs retained |
| AUDIT-002 | Static content warnings | Open: 65 warnings remain for review; they are not automatically confirmed game defects |
| BUILD-001 | Windows build not established | See [Actions build status](../BUILDING.md). Interactive launch remains unverified |

The complete owner-supplied 0.8.9 pack is pending. Visual and audio sync, actual gameplay, the debug APK on a physical Android device and the Windows package on a Windows machine still need manual verification. Historical setup and audit notes below refer to the imported baseline.

The original ZIP's long zeroed regions cannot be repaired by rebuilding headers alone. The recovery uses documented same-archive/upstream donors, with original size/CRC validation, Git donor hashes and recovered SHA-256 values. No complete pre-damage SHA-256 manifest is available, so stronger original byte-identity proof remains unavailable.

Five content/conversion tests and 14 startup-helper checks passed; one provenance test was skipped. No interactive game feature has been marked passed.

Keep the repository private. Preserve asset-specific licenses as well as engine/dependency licenses. A source-code license does not establish public redistribution permission for every bundled resource.

Future confirmed engine issues must include a source revision, environment, exact reproduction, expected/actual result and evidence. Link a real fix and regression result before marking them resolved.

The current host has no detected MSVC installation or Windows SDK and is not running elevated. Native compiler setup remains required. Supplied native-binary license completeness must be reviewed before any public release.

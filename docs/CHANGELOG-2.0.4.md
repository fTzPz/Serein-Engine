# Serein Engine 2.0.4 — development build 20014

Not a verified release. Psych API remains 1.0.6.

## Release candidate preparation
- Chart Doctor: read-only diagnostics for sectioned Psych/Serein, Psych v2 and V-Slice charts; detects invalid note fields, duplicate starts, overlapping sustains, malformed events and timing metadata; exports JSON reports.
- Chart Converter uses the state-owned editor file picker for import/export on desktop and Android. A failed replacement no longer leaves the previous converted result eligible for export.
- Version/build mirrors and stable update endpoint separated from development metadata.
- Local release acceptance checker binds all required evidence and distinct package digests to the exact Git revision; it never compiles or publishes.
- Android package cross-validation rejects reused APKs and empty native-library evidence.
- Runtime verification pending; no new native builds started.

## Source changes
- Deterministic chart generation, sensitivity, onset validation and sustain bounds.
- Mobile quick-tap timestamp preservation, lane tracking guards and hitbox visual response.
- Native beat zoom stacking prevention.
- Asset loading fallback and shader path validation.
- Script interpreter availability checks.
- Shadow transform validation and missing frame guards.
- Main menu fallback labels and beginner editor guidance.
- Official asset comparison utility.

## Dependency review
19 pinned entries; all commit IDs have valid SHA-1 syntax. Project haxelib entries not in lock: hxcpp-debug-server. Resolve debug-only dependency before debug builds. No installation or upstream revision verification performed. Existing Plus-derived dependencies remain pinned.

## Release gates (not passed yet)
- Compare official FNF assets and restore charts, offsets and atlas pairs without redistributing unauthorized assets.
- Test Erect/Nightmare audio synchronization, camera and scoring.
- Test Android rapid taps, multitouch, sustains, pause and resume.
- Test Psych 0.6.3/0.7.3/1.0.4, Codename and V-Slice fixtures.
- Verify editors save/reload and gameplay parity; finish Blue V2 and independent FPS Plus compatibility.
- Run regression scripts and manual Windows/Android builds. No successful build claimed.

# Serein Engine 2.0.4 — development build 20014

Not a verified release. Psych API remains 1.0.6.

## Release candidate preparation
- Chart Doctor: read-only diagnostics for sectioned Psych/Serein, Psych v2 and V-Slice charts; detects invalid note fields, duplicate starts, overlapping sustains, malformed events and timing metadata; exports JSON reports.
- Chart Converter uses the state-owned editor file picker for import/export on desktop and Android. A failed replacement no longer leaves the previous converted result eligible for export.
- Version/build mirrors and stable update endpoint separated from development metadata.
- Local release acceptance checker binds all required evidence and distinct package digests to the exact Git revision; it never compiles or publishes.
- Android package cross-validation rejects reused APKs and empty native-library evidence.
- Native builds are paused. Device verification is pending.
- Playback, Freeplay and the chart editor use the selected instrumental and signed voice delays. Correcting drift on one track leaves synchronized voices running.
- Story Mode and Freeplay resolve exact difficulty identifiers first, then unique case-insensitive matches. Custom difficulties can display their own text.
- Week 6 checks the requested language and fallback dialogue as text assets. The mask event codec retains typed off values. Weekend health reactions follow the current actor after swaps.
- The local pack checker can install verified files into a new directory without replacing existing mods.

## Source changes
- Deterministic chart generation, sensitivity, onset validation and sustain bounds.
- Mobile quick-tap timestamp preservation, lane tracking guards and hitbox visual response.
- Beat Zoom: one transient game/HUD pulse layer for native, V-Slice, Psych and Codename events; mapped timing handles fractional rates, BPM changes and late frames. Authored base zoom remains separate; preferences and pause/seek lifecycle are respected. Settings are available directly in the new Options menu. Runtime verification pending.
- Asset loading fallback and shader path validation.
- Script interpreter availability checks.
- Shadow transform validation and missing frame guards.
- Main menu fallback labels and beginner editor guidance.
- Official asset comparison utility.

## Dependency review
19 pinned entries; all commit IDs have valid SHA-1 syntax. Project haxelib entries not in lock: hxcpp-debug-server. Resolve debug-only dependency before debug builds. Matched every package name and version to the manifest at its locked commit and checked both patches against their recorded input and output hashes. Full native installation still requires platform verification. Existing Plus-derived dependencies remain pinned.

## Release gates (not passed yet)
- Compare official FNF assets and restore charts, offsets and atlas pairs without redistributing unauthorized assets.
- Test Erect/Nightmare audio synchronization, camera and scoring.
- Test Android rapid taps, multitouch, sustains, pause and resume.
- Test Psych 0.6.3/0.7.3/1.0.4, Codename and V-Slice fixtures.
- Verify editors save/reload and gameplay parity; finish Blue V2 and independent FPS Plus compatibility.
- Run regression scripts and manual Windows/Android builds. No successful build claimed.

## Campaign and editor changes awaiting runtime verification

- Story Mode checks the next chart before switching states. Freeplay previews, gameplay, external events and editor audio follow bundled Erect remix folders.
- Stage coordinate validation also covers imported stages. The character camera helper follows the player X sign convention used by gameplay. Campaign lights clean up cached characters. DisableMask and EnableMask with off, false or 0 remove the tank mask.
- PhillyStreets accepts a Nene Reaction event. An empty first value uses surprised if installed, otherwise hairBlowNormal when available. The stage skips busy characters and knife sequences. No teaser timing or replacement animation is included. The chart author must supply the cue.
- Cutscene queues work in intro-video.json and ending-video.json. A v1 file still selects a single video. A v2 file uses a clips array of 1–64 entries. Each entry has a relative clip ID and boolean skippable and storyOnly fields. Missing videos are skipped. The last playable video hands control back to the song. The editor saves one clip as v1 and multiple clips as v2. It can reorder clips and preview both mode filters. Example configuration

```json
{"version":2,"clips":[{"clip":"opening","skippable":true,"storyOnly":true},{"clip":"transition","skippable":true,"storyOnly":false}]}
```

- Chart Doctor opens in place via Check or F2. Local chart replacements use verified temporary files with rollback. Backup rotation groups files by local document and song. Unsaved and URI backups require manual cleanup.
- Run python3 tools/audit_campaigns.py and python3 tools/audit_stage_offsets.py from a checkout. These inspect paths and metadata only. Verify remix playback and event sync, character swaps, low health, video skip/failure and chart recovery on devices before release.

## Camera pulse acceptance (pending native test)
- Test stage bases 0.5, 1.0 and above 1.35 at 30/60/120/144 FPS, variable BPM and playback rates. Compare game and HUD strength 0 and 1; toggle the global camera effects setting.
- Check chart bopping on/off, fractional rate and offset, one-shot events, simultaneous authored zoom, the Tutorial camera transition, backward/forward seek, restart, pause, cutscene and death.
- The automatic legacy cadence now follows `camZoomingInterval` (default 4 musical beats) rather than section length. Periodic camera effects run after same-time chart events; script beat callbacks are retained but execute before the resolved engine pulse. Direct script writes to camera zoom can take ownership from the transient layer. Validate custom mods on both targets.
- Source-only contract: `python3 tools/test_camera_pulse_source.py`. Existing runtime fixture: `python3 tools/test_jslice_features.py` (requires Haxe; deliberately not run during source-only work).

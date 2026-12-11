# Testing

## Actual results

[GitHub Actions validation](https://github.com/fTzPz/Serein-Engine/actions/runs/48879471665) on 56f7e944 used Ubuntu 24.04, Haxe 4.3.7 and the pinned Moonchart and Iris revisions. No interactive device tests have been run. See [current native results](../BUILDING.md).

| Check | Observed result |
| --- | --- |
| Integrity | All 224 stored native files verified. All 908 selected Codename resources staged. |
| Bundled content | 26 standard song entries and 34 Erect/Nightmare charts across 17 songs checked. Five cases passed. Original P-Slice manifest test skipped because its input is unavailable. |
| Converter | 202 checks with Moonchart and 201 in the standalone configuration. Both runs exercise overlapping fixtures. Codename profile tests passed. |
| Scripting | Iris and Tea retained state between callbacks, LuaJIT ran an isolated event callback and parsed both Lua examples. Full in-game API compatibility remains untested. |
| Platform checks | 29 desktop and 31 mobile control checks. 138 desktop and 140 Android runtime helper checks using adapters. Five Java ZIP fixtures and the storage migration test passed. |
| Media | 551 OGG, 1072 PNG, 455 XML, 692 JSON, four MP4 and 11 font files passed format checks. These are container and format tests. |
| Song creation and playback logic | 125 generation checks, 81 Vorbis writer/loader checks, 101 resolver and playback-adapter checks and 33 filesystem resolver checks passed. |

### Historical input checks

Actual non-game checks: all 3880 recovered source entries and all 224 native-library entries pass CRC; independent 7-Zip validates the recovered source; both initially damaged complete OGG files decode without errors; 14 production startup-helper checks pass; content/conversion unit tests report 5 passes and 1 provenance skip. The static auditor exits 1 with 18 reviewed false positives and 65 warnings still requiring review. These results do not turn any manual gameplay case into PASS.

Repository, archive, host-tool, unit and static checks are not interactive gameplay validation. The procedure below is a manual test checklist, not a passing test report.

## Result statuses

- `PASS`: the documented steps were executed and the expected behavior was observed.
- `FAIL`: the steps were executed and actual behavior differed from the expectation.
- `BLOCKED`: an identified prerequisite prevented execution.
- `NOT RUN`: the procedure has not been executed.
- `NOT APPLICABLE`: source or build inspection confirms that the capability is absent from the tested baseline; include the evidence.

An unknown feature remains NOT RUN or BLOCKED, never NOT APPLICABLE merely because it has not been found yet.

## Test run record

Before a run, record the date, tester, source commit, build command and exit code, executable and resource hashes, dependency versions, Windows version, CPU/GPU, graphics driver, display resolution/refresh rate, audio device, settings, enabled mods, and fixture identifiers.

Use a separate test directory and save profile where supported. Back up existing saves before changing settings or testing recovery. Retain the original resources. Record exact paths only in private logs when needed.

For every case, record steps actually executed, expected result, actual result, status, duration, and log/screenshot/video location. Do not put credentials in evidence. Record baseline measurements before imposing performance thresholds.

## Baseline cases

All cases below currently have status **NOT RUN**. Source/resources are available locally, but no verified game executable is available for interactive execution.

| ID | Area | Status |
| --- | --- | --- |
| T01 | Game launch | NOT RUN |
| T02 | Main menu | NOT RUN |
| T03 | Song loading | NOT RUN |
| T04 | Story Mode | NOT RUN |
| T05 | Freeplay | NOT RUN |
| T06 | Settings | NOT RUN |
| T07 | Saves | NOT RUN |
| T08 | Gameplay | NOT RUN |
| T09 | Editors | NOT RUN |
| T10 | Mod loading | NOT RUN |
| T11 | Lua and HScript, if present | NOT RUN |
| T12 | Shaders | NOT RUN |
| T13 | Fullscreen and display transitions | NOT RUN |
| T14 | Long-session stability | NOT RUN |

### T01 — Game launch

Prerequisite: a built Windows x64 executable with the expected resource tree.

1. Start it from the documented working directory with a fresh test profile.
2. Observe initialization, title screen and transition to the menu.
3. Exit using the game UI; check whether its process terminates.
4. Relaunch from a path containing spaces. Test non-ASCII paths separately.
5. Try starting from Explorer and the documented command line if supported.

Expected: initialization reaches the menu, required resources load, audio starts as intended, and exit leaves no stuck process. Record startup time, logs, missing runtime libraries, and actual failure messages.

### T02 — Main menu

1. Navigate every visible menu option with each supported input device.
2. Activate each option and return to the menu.
3. Repeat rapid selection changes, cancellation and repeated opening.
4. Check selection feedback, text layout and menu audio.

Expected: selection matches the activated screen, return paths work, and repeated navigation causes no soft lock or duplicate audio. Do not infer hidden menu entries.

### T03 — Song loading

1. Enumerate songs actually supplied by the archives.
2. Load each available difficulty of a representative short and long song.
3. Check chart identity, instrumental/vocal tracks, stage and characters.
4. Return to selection and load another song repeatedly.
5. In a disposable resource copy, test a missing chart or audio file.

Expected: valid content loads consistently and matches its metadata. Capture missing-file behavior exactly; no recovery capability is assumed until verified. Identify any bundled song or difficulty not exercised.

### T04 — Story Mode

1. Enter Story Mode and inspect all available weeks and difficulties.
2. Start an available week and finish its full song sequence.
3. Exercise pause/resume, retry and game-over paths where available.
4. Check inter-song transitions, results, return navigation and unlock/progress state.
5. Restart the game and inspect persisted progress.

Expected: the selected sequence, difficulty, transitions and saved progression remain consistent. Record every untested week and difficulty.

### T05 — Freeplay

1. Browse the actual song/difficulty list, including fast repeated navigation.
2. Start songs from different parts of the list.
3. Complete, fail, retry and cancel runs using supported routes.
4. Inspect scores and selection state, then relaunch.

Expected: selected content is loaded, return paths remain usable, and recorded scores match completed runs.

### T06 — Settings

1. Inventory all settings and record defaults.
2. Change each setting individually, apply it and inspect the visible or audible effect.
3. Test supported input rebinding, volume, timing, graphics and accessibility options.
4. Leave and re-enter settings, then restart.
5. Restore the test profile to its original configuration.

Expected: values apply and persist as designed; cancellation and reset behavior match the UI. An exposed option with no effect is a finding, not a pass.

### T07 — Saves

1. Locate and back up the actual test-save files after inspecting source behavior.
2. Create new progress, scores and settings; exit normally and relaunch.
3. Verify that unrelated saved fields survive each update.
4. Test an original v2.0.1 save against any patched build using a copy.
5. Test missing and malformed save data only in the isolated test profile.

Expected: ordinary writes persist correctly and compatibility is preserved where supported. Record malformed-data behavior without assuming automatic recovery. Never corrupt the owner's real save.

### T08 — Gameplay

1. Use known charts containing sustained notes and tempo/event variations where supplied.
2. Exercise hits, misses, simultaneous inputs and held/released notes.
3. Check judgments, combo, health, score, animation and song completion.
4. Pause/resume, retry, lose focus and return; observe timing and audio.
5. Compare short and long charts at documented settings and supported frame rates.

Expected: input, chart progression and audio stay consistent, scoring follows the implemented rules, and state transitions do not desynchronize or hang. Record the actual timing method; visual inspection alone does not prove millisecond accuracy.

### T09 — Editors

1. Inventory all editors actually present and open each through its real entry point.
2. Load a copied original resource, change a visible property and preview it.
3. Save to a new file, close, reopen and compare the saved data.
4. Load the result in the game.
5. Exercise navigation and implemented undo/redo or unsaved-change prompts.
6. Open invalid data and record handling.

Expected: edits survive round trips without losing unrelated fields and produce the intended in-game result. Follow [EDITORS.md](EDITORS.md) for resource-specific checks.

### T10 — Mod loading

1. Confirm the loader and documented format from source.
2. Test the original game with no mods.
3. Enable one valid minimal fixture; verify an observable resource or behavior change.
4. Disable it, restart if required, and verify original behavior returns.
5. Exercise multiple mods, a conflicting override, missing metadata and missing assets in disposable fixtures.

Expected: discovery, ordering, activation and error behavior match the implementation. Record the exact fixtures and supported compatibility versions.

### T11 — Lua and HScript

Perform this separately for each runtime confirmed in the tested build.

1. Run a minimal script using a verified startup callback.
2. Verify an observable gameplay callback and supported data access.
3. Test unload/reload behavior if implemented.
4. Introduce a syntax error and then a runtime error in test-only scripts.
5. Capture diagnostics and whether the game continues or exits.

Expected: valid scripts run as documented and errors are reported consistently. Do not claim script isolation or Lua/HScript compatibility without evidence. If a runtime is absent, mark only its case NOT APPLICABLE with source/build evidence.

### T12 — Shaders

1. Confirm actual shader support and graphics requirements.
2. Enable an original shader and compare its intended effect with it disabled.
3. Switch songs/scenes and relevant quality settings.
4. Exercise fullscreen, resize and focus changes while the shader is active.
5. Test an invalid shader only in an isolated resource copy.

Expected: supported effects render correctly and transitions remain usable. Record GPU, driver, compilation errors, fallback behavior and frame-time changes.

### T13 — Fullscreen

1. Switch between windowed and fullscreen using supported controls.
2. Repeat during menu navigation, gameplay pause and editor use where supported.
3. Exercise focus loss, minimize/restore and available display resolutions.
4. Check cursor/input mapping, UI clipping, aspect ratio and audio continuity.
5. Restart and inspect display-setting persistence.

Expected: supported transitions preserve rendering, input and game state without an unrecoverable black screen. Record the monitor configuration and untested display modes.

### T14 — Long-session stability

1. Run at least two hours using a documented mix of repeated songs, menu transitions, Story/Freeplay, and applicable editors/mods.
2. At 0, 15, 30, 60 and 120 minutes, record process private memory, handle count, CPU load and frame-time samples with the same measurement method.
3. Repeat representative transitions after the session and then exit normally.
4. Retain crash logs and the last action if a failure occurs.

Expected: no crash, hang, persistent audio/timing degradation or reproducible unbounded resource growth. Asset caching may cause bounded growth; investigate observed trends. Report the actual duration if interrupted, and do not claim a completed two-hour test.

## Automation follow-up

After source discovery, identify existing build checks and meaningful tests for chart parsing, saves, resource resolution, and other deterministic code. Record real commands and outcomes. Automated build success does not replace interactive gameplay, editor, display-mode or session validation.

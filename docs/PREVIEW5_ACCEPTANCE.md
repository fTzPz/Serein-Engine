# Preview 5 fidelity acceptance — Serein 2.0.4

Status: planned, not verified. Preserve original gameplay by default; keep Serein extensions optional and preserve Psych/Codename compatibility.

| Area | Acceptance criteria |
|---|---|
| Content | Inventory every upstream Preview 5 week, song, difficulty and character mix against a pinned upstream revision; verify charts, audio, stages and events individually. |
| Erect/Nightmare | Compare original note timestamps, lanes, sustains, BPM changes, events, camera, character animations, stage lighting, shader parameters and layer ordering. Do not substitute generated charts. |
| Pico/BF mixes | Verify each officially available variation, correct player, opponent, vocals, instrumental, chart and score isolation. Do not invent unavailable mixes. |
| Input | Test rapid alternating taps, simultaneous lanes, ghost tapping on/off, hold release/repress, touch cancellation, focus loss and duplicate judgment prevention. |
| Frame pacing | Compare identical input/chart fixtures at 60/90/120/144/240 FPS where supported; verify judgments and audio sync; record frame-time percentiles. |
| Graphics | Compare reference captures at matching song timestamps; verify lighting, blending, shading and shader fallbacks on Windows and Android. |
| Memory | Repeat song/menu transitions and measure memory and frame times; distinguish bounded caches from leaks. |
| UI | Match original menu, character selection, results, pause, transitions and animations where applicable; keep extended Serein settings accessible. |
| Compatibility | Run original content without mods, then separate Psych, Codename and V-Slice fixtures. |

## Release gate
Record source SHA, upstream reference, device, build logs, test settings, expected and actual results, and captures. Mark individual cases PASS only after execution. Keep asset provenance and licenses. No paid runners without owner agreement.

## Original-first policy
Use only official FunkinCrew Preview 5 source and assets pinned to the verified release revision as the baseline. Do not use fan mods or ports to fill missing official content. Port official lighting, shader logic, parameters, event timing and layer ordering before introducing optional enhancements. Existing Serein lighting presets are provisional and must not be treated as verified upstream equivalents. Keep custom effects opt-in and separate from the original mode. Verify official song and mix availability before adding entries.

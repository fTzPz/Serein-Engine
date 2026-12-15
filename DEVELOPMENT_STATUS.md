# Serein Engine — development status

Date: 2026-12-14. Baseline: `d44bd9198bce5805f36780c21262d52e290a39ec`. Work remains on the foundation branch.

| Area | Status | Evidence / next gate |
|---|---|---|
| Source intake | IMPLEMENTED | Recovered source import; see docs/reports/PHASE_01.md. |
| Windows x64 | BLOCKED | Actions run 49364433994 failed before any recorded steps. Job log unavailable (404). |
| Android ARM64 / ARMv7 | BLOCKED | Actions run 49364434081 failed before any recorded native steps; APK job skipped. Logs unavailable (404). |
| Psych chart compatibility | IMPLEMENTED | Previous normal-chart layer resolution change; full gameplay not tested. |
| Psych script discovery | IMPLEMENTED | Recognizes .hx/.hscript/.sscript/.sscript24/.hscript270 in three PlayState folder scans. Named implicit .hx search checks alternative formats within each mod layer. Explicit interpreter requests stay exact. Failed loads return false and trace diagnostic. |
| Codename compatibility | IMPLEMENTED (partial) | Existing adapter and prior layout/HUD changes; real mod acceptance pending. |
| Other acceptance stages | NOT_PASSED | See foundation handoff and original technical specification. |

Regression harness: `python3 tools/test_psych_script_files.py`. Also rerun `tools/test_compat.py` and native compilation before integration. Haxe and Android SDK are not present in the current editing container. Tests added but Haxe execution not claimed. Source changes are not a substitute for real mod testing. The build jobs produced no new EXE/APK. No physical device testing performed.

Do not rerun paid builds or modify billing settings. This source checkpoint uses skip-ci to avoid automatically repeating both currently failed native workflows. When an authorized free build environment is available, run the workflows at the new HEAD or execute the documented pinned-toolchain build steps. Main/develop remain untouched. No release published.

Next: validate the new script discovery in actual Psych mods and run the original full acceptance matrix, including Week 6, Erect/Nightmare, PC-to-Android shaders and touch input.

## Follow-up compatibility and menu checkpoint

- Psych legacy chart conversion normalizes historical Boolean note types, including absolute GF lanes; invalid section beat counts use the legacy step count.
- Codename uses exact/unique case-folded folder resolution for direct lookup, chart listing, script discovery and pack detection. No cached directory listing can hide an imported asset. Ambiguous case-folded direct lookup is rejected.
- Blue menu transitions are now handled in the existing transition substate instead of two successive outgoing effects. Story uses vertical panels; other menu routes use horizontal bands, with a matching destination reveal, old script hooks, low-quality/vanilla fallback, and no new shader dependency.
- Updated production-code regression harnesses: test_compat.py, test_codename_full_layout.py, test_foundation_visual_math.py. These are added assertions, not a claim of passing Haxe execution or rendered gameplay.

Native builds remain blocked; full real-mod compatibility remains partial and unverified. No release or merge. This commit skips automatic CI to avoid the known failed build environment.

Additional loader fixes: the production FunkinLua constructor now calls its existing tested-in-isolation initialization helper, closes rejected Lua states, removes rejected entries from the host list, and exposes the actual initialization result. Named Lua loading respects the runtime profile and returns that result instead of unconditional success. Codename named scripts use exact or uniquely folded filenames as well as directories. The Lua harness now also checks the actual constructor wiring. Native/Haxe tests still require a usable toolchain.

## Character projection checkpoint (2026-12-15)

- Stage 10: initial opt-in color reflections and configurable opacity implemented for regular sprite frames and Animate atlas projections, using the existing shadow renderer. Character Editor controls and JSON round-trip support added; old character defaults remain unchanged. No original assets changed.
- Added regression assertions to tools/test_character_shadow.py and documented the new fields in docs/CHARACTER_REFLECTIONS.md. Native rendering, editor UI and scripting still require verification. Physical mirrors/water, masks, true 3D shadows and new chart event/tween API are not implemented. Status: IMPLEMENTED (partial), not PASSED.

- Original-content safeguard: the old CPU-drawn perspective floor now requires both player permission and explicit Boolean `perspectiveFloor: true` in the stage JSON. Stage Editor exposes and saves this flag. Existing stages without it remain unchanged even when the global setting is enabled. This is separate from the authored Away3D scene runtime; no new mesh features are claimed. Added tools/test_perspective_opt_in.py; Haxe execution pending.

## P0 input and shader checkpoint

- Rhythm hitbox lanes track individual sampled pointer IDs, allowing additional finger taps without releasing a held lane. Other buttons and preview retain legacy behavior. Modal cancellation clears the tracker. Mobile controller polling uses controller-only press edges instead of replaying touchscreen press edges. Added headless Haxe pointer tracker cases (including 100 repeated taps). This is still frame-sampled input; native sub-frame queue, mixed-input releases and physical multitouch validation remain outstanding.
- GLES adapter recognizes unambiguous texture() calls on plain sampler2D/samplerCube uniforms and rewrites them to legacy texture2D/textureCube calls. Modern explicit versions and authored texture overloads/macros are preserved. Added shader compiler fixtures. This does not implement a general desktop GLSL translator.
- Current environment lacks Haxe, Android SDK, glslang and Windows cross compiler. Haxe download failed with DNS resolution failure. Native builds and new production Haxe tests not executed. No paid CI or main/develop modification.

## Engine Lab prototype

Added an independent in-game timing draft workbench, reference-vs-draft comparison and JSON import/export. Drafts are deliberately not gameplay configuration. Added production model test harness; native compilation and UI verification pending.

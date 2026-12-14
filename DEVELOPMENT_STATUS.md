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

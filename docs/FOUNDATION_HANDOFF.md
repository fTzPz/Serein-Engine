# Serein foundation: first integration pass

Base: develop at 3c3e61a37fd8e95f43efc78dbdb5018637c2a665. This branch is an isolated source checkpoint; native compilation and device tests are pending.

## Changes
- Codename discovery recognizes global.hx and discovers child mods inside engine distributions even if the shared base has no charts.
- Bar exposes setParent and numDivisions for script-driven HUDs; bound values bypass additional smoothing. Native optional smoothing is elapsed-time based (same coefficient at 60 updates/s). This is a partial FlxBar compatibility surface, not a full replacement.
- SScript defines include Android/mobile/cpp when compiled for those targets.
- Story Mode and Freeplay have a short blue sprite-only wipe before the existing transition. Low quality and vanilla transition settings skip it. The original menu atlas and routing are retained.
- Existing Codename layout test gains four regression assertions.

## Next acceptance gates
1. Run tools/test_codename_full_layout.py, tools/test_mainmenu.py, tools/test_compat.py and native compile. Review all new Bar behavior (parent binding, null, bounds, precision, tracking, script reflection, camera and reset). Add actual Haxe runtime regression coverage for Bar and menu animation.
2. Run supplied Psych 0.6.3/0.7.3 and Codename 1.0.1 examples in isolation. Record first failing callback and fix generic API boundaries, not mod-name special cases. Never distribute third-party assets without permission.
3. Implement precise per-touch input queue; PBOT1 gameplay, holds, health and results for original V-Slice only; preserve legacy gameplay profiles.
4. Extend production GLSL/GLES pipeline; run existing syntax and GLES tests and physical Android visual comparisons. Do not silently drop shaders.
5. Finish blue menus, Quick Menu, waveform and camera editor, Shadows Editor, full 3D scenes, audio mixer and V-Slice content import.
6. Build Windows x64 and Android ARM64, ARMv7 where supported; test on actual hardware. No multiplayer. Do not remove required third-party notices.

No full-game compatibility or percentage of completion is established by this checkpoint.

## Reproduction materials

Use existing private repository, source packages and pinned dependencies. Do not copy upstream artwork/code from MultiSlice.

- Original FNF blog: https://funkin.me/blog/2026-11-14/
- Preview #4 Windows: https://drive.google.com/file/d/1VqjH8hih5lcFcgu8bU2u3HmGqIfB22NJ/view
- Official editor reference images: https://github.com/FunkinCrew/funkin.me/tree/master/static/img/2026-11-14
- Psych upstream: https://github.com/ShadowMario/FNF-PsychEngine (compare 0.6.3, 0.7.3, 1.0.4)
- Codename upstream: https://github.com/CodenameCrew/CodenameEngine
- MultiSlice behavior reference: https://github.com/MultiSliceCrew/MultiSlice
- Hen's PA Fanbuild: https://www.mediafire.com/file/a2oh47yq0cpn43j/Hen%2527s_PA_Fanbuild.zip/file
- Corruption V50 (P2): https://drive.google.com/file/d/1cmPopwZtTwf9V_aaaVIU7qcFxHQ7klhA/view (version unverified; 2.32 GB; inspect archive separately)
- JII Shucks Hotfix V2: https://drive.google.com/file/d/1SP2ru0l3B2U-IzdUNbjh80KOPTCPVJcE/view
- Irida Demo Release: https://drive.google.com/file/d/1_mTrZ2KJWKR-g5TaOA8to63RNERDkPFm/view
- Shucks Collection V3.5: https://drive.google.com/file/d/1MQxl5vWRsOO9s-WN-NYb-pV2XI7U0g4g/view
- Shucks Hotfix folder: https://drive.google.com/drive/folders/19aC8R3zYalV5FWbL1KDaUpz3Nq-krIOX
- Irida target build: https://github.com/CodenameCrew/CodenameEngine/actions/runs/18815578878

Provided video references are local input materials, not committed to the repository: Record_2026-12-11-14-48-36_f3d9dda2c0034a80f7d19d5e01adcb87.mp4 (touch/spam), MultiSlice - New Menu (Test)_1080p.mp4 (menu transitions). Keep UI in the existing Blue UI style; retain the atlas instead of adding unrelated illustrations.

Run `python tools/test_foundation_visual_math.py` for the production display math. The test is added, but not executed in the current environment. Then run the existing layout/compatibility tests and native builds. Source inspection is not evidence that real mods or APK rendering work.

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

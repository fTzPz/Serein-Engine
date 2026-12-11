# Serein Engine v1 — Psych Extended 1.0.2 migration

Target reference: [Psych Extended 1.0.2](https://github.com/PsychExtendedThings/Psych-Extended-1.0.2/releases), tagged beta2. Upstream repository uses Apache License 2.0.

## Applied in this branch
- The Serein title and main menu no longer display J-Slice branding or its menu background/panel graphics. Menus use Serein-colored procedural surfaces. Existing J-Slice source files remain for historical compatibility, but are not intended to appear on the main navigation surfaces.
- Desktop no longer instantiates the gameplay touch controls or mobile touch navigation inside Options.
- Options contains a "Scripts" screen. Game-session Lua/HX/SScript loaders honor the selected "Both", "HX / SScript", "Lua" or "Off" mode on the next song load.
- Erect / Nightmare song suffixes are normalized *only when selecting a vanilla fallback stage*. Song charts with explicit stage declarations remain authoritative.
- Restored base stage mapping for the new Weekend 1 songs Darnell, Lit Up, 2Hot and Blazin.

## Not completed or validated by these patches
- Replacing the entire native engine base with Psych Extended: its source tree and native library/toolchain differ. A source drop-in is not verified and would break the existing build.
- Supporting every old/new Psych/Lua/HScript/HSC API and arbitrary third-party scripts. "HX / SScript" currently shares the existing Serein Haxe script adapter, while additional format adapters require isolated tests.
- Universal PC GLSL shader compatibility on Android: desktop GLSL is not always valid on GLES. A shader conversion/validation layer needs real samples and GPU testing.
- Full modchart parity, complete character/note/stage offset corrections, and Erect/Nightmare song assets: require content-aware audits, verified resources and gameplay testing.
- Full J-Slice removal from historically named source folders, test fixtures or licenses: branding removed from active title/main menu first.

## Release requirements
Compile Windows/Android, confirm menu startup, verify that desktop has no touch overlay, run script-mode fixtures and per-song stage/chart/asset checks. Keep prior verified main branch build available until these pass.

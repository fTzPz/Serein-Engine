# Architecture

## Source-confirmed structure

The supplied Project.xml declares Haxe entry point `Main`, application version 2.0.1 and build 20011. `source/backend/EngineInfo.hx` identifies the direct base as Plus Engine 1.3, commit `f8716b57ad46c54230af44384786c946407b3522`; Plus has Psych Engine 1.0.4 lineage. The source also contains P-Slice components and Codename compatibility code.

| Area | Confirmed source locations | Validation limit |
| --- | --- | --- |
| Startup | `source/Main.hx`, `source/backend/Startup.hx`, `source/backend/EngineInfo.hx` | Startup helper tests passed; the game was not launched |
| Menus and state flow | `source/states/TitleState.hx`, `MainMenuState.hx`, `StoryMenuState.hx`, `FreeplayState.hx` | Source present; interactive behavior untested |
| Gameplay | `source/states/PlayState.hx`, `source/backend/Conductor.hx` | Source present; timing and scoring untested |
| Settings and persistence | `source/backend/ClientPrefs.hx`, `source/backend/Highscore.hx` | Save format and compatibility audit pending |
| Resources | `source/backend/Paths.hx`, `source/backend/AssetLoader.hx`, Project.xml asset declarations | Recovered ZIP checked; runtime resolution still needs review |
| Mods and compatibility | `source/backend/Mods.hx`, `source/backend/codename/`, `source/psychlua/` | Loader/runtime code present; execution untested |
| Editors | `source/states/editors/`, `shared/serein/` | Inventory available; edit/save/reload not tested |
| Rendering/extensions | OpenFL/HaxeFlixel, `source/modchart/`, 3D and shader code, Away3D dependency | GPU behavior not tested |
| Build inputs | Project.xml, `tools/dependency-lock.json`, vendored scripting sources | Exact full native build not attempted |

There are 534 Haxe files under `source/`; all passed the original ZIP CRC checks. The two damaged Haxe files were external Stress runtime scripts under `assets/`; they have now been restored using checksum-matching upstream text and original CRLF endings.

## Audit observations

The bundled content auditor reported 18 missing stage renderers. All 18 were checked against grouped `switch (curStage)` cases in PlayState.hx and their existing class files; these are static-auditor false positives. Raw failure logs are retained. The other warning-level findings and runtime interactions remain under review.

This is an intake architecture map, not a completed full source audit or a replacement engine design. Preserve the baseline; agree with the owner before serious architecture changes.

# Architecture

## Evidence status

No engine architecture has been verified. The source archives are not yet available. This document deliberately makes no assumptions about a framework, language, directory layout, or upstream engine lineage.

## Source audit deliverables

For each subsystem, record the real file paths, entry points, responsibilities, dependencies, relevant data formats, and evidence revision.

| Area to inspect | Questions to resolve | Current evidence |
| --- | --- | --- |
| Startup and application lifecycle | Entry point, initialization order, shutdown and error handling | Not inspected |
| State and menu flow | Main menu, Story Mode, Freeplay, transitions and return paths | Not inspected |
| Asset and song loading | Resolution rules, caching, chart/audio synchronization and missing-file handling | Not inspected |
| Gameplay | Timing source, input, judgments, scoring, pause/resume and end conditions | Not inspected |
| Settings and saves | Schema, location, persistence, defaults and compatibility | Not inspected |
| Rendering and audio | Backends, resolution, shaders, fullscreen and device handling | Not inspected |
| Modding and scripting | Discovery, overrides, load order, script runtimes and error propagation | Not inspected |
| Editors | Existing tools, supported formats, serialization and gameplay preview | Not inspected |
| Build and packaging | Manifests, platform flags, dependency acquisition and asset inclusion | Not inspected |

## Preservation baseline

Keep original source and resource evidence before applying fixes. Describe the actual architecture after inspection; do not design a replacement architecture to fill gaps in this document.

Potential architecture changes must state the concrete problem, compatibility impact, migration requirements, alternatives, and validation strategy, and must be agreed with the owner before implementation.

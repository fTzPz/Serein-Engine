# Dependencies

## Status

The engine dependency inventory is **not established**. No language, framework, compiler, SDK, native library, or scripting runtime has been confirmed from the source.

Host tools found on PATH are Git 2.56.1.windows.2 and GitHub CLI 2.106.1. These are repository tools and are not evidence of engine runtime dependencies. See [BUILDING.md](../BUILDING.md) for host probe limits.

## Required inventory

Create one entry per verified dependency with:

- Name and role: build-time, runtime, editor-only, development-only, or optional.
- Exact version or immutable Git revision.
- Manifest or source file that requires it.
- Official acquisition location and archive hash where relevant.
- Required Windows x64 compiler/ABI settings and installation steps.
- License, attribution and distribution notices found in the original materials.
- Whether it is bundled, downloaded, optional, or platform-specific.
- Actual setup and build verification results.

## Configuration rules

Prefer versions required by the original v2.0.1 manifests and documentation. Do not upgrade everything to current versions before attempting the original build.

Inspect dependency setup scripts before running them. Record unavailable packages and any substitution with its reason and compatibility evidence. Preserve bundled third-party source and notices.

Do not state that dependencies are pinned until every relevant transitive dependency or known resolution limitation is recorded. Do not publish credentials or authenticated download URLs in this inventory.

## Open questions

The two archive locations, original build manifests, bundled resources, compiler requirements, native SDK requirements, and optional scripting dependencies are all pending inspection.

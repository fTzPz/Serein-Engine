# Modding

## Current support

Mod support has not been inspected or tested. Lua and HScript availability is unknown. No folder layout, callback name, script API, metadata format, or override rule is documented as supported yet.

## Audit checklist

- Locate the real mod discovery and loading code, if present.
- Identify enabled-mod storage, ordering, asset search paths, and conflict resolution.
- Record supported song, chart, character, stage, note, event, and shader extension points only when confirmed.
- Identify runtime dependencies and compile flags for each scripting language.
- Record script lifecycle, callback signatures, variable access, error reporting, and reload behavior.
- Determine what a script can access. Do not describe a runtime as sandboxed without evidence.
- Identify existing examples and their licensing.
- Compare behavior against the original v2.0.1 distribution.

For every supported capability, add a source path, example from the original materials where available, and a test result. An absent capability is an audit finding, not permission to implement a new system before baseline verification.

## Compatibility and validation

Preserve original mod formats where possible. Test a valid minimal mod, disabled and enabled states, conflicting overrides, missing assets, and broken scripts using disposable test fixtures.

Keep the original game resources intact. Separate fixture failures from engine failures. Follow [TESTING.md](TESTING.md) for recording results.

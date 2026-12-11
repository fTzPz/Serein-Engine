# Modding

## Confirmed source presence

Project.xml enables `MODS_ALLOWED`, `LUA_ALLOWED` and `HSCRIPT_ALLOWED` for desktop/Android builds. The project includes `source/backend/Mods.hx`, `source/psychlua/`, Codename compatibility code under `source/backend/codename/`, mod menus and supplied example/template resources.

The dependency lock includes linc_luajit and hscript-iris. Project.xml also includes vendored SScript 7.7.0 and hscript-improved, plus optional relocated modern scripting classpaths. Their exact interaction and compatibility boundaries need a source/runtime audit; no callback API is invented here.

The supplied content/conversion tests passed five cases and skipped one provenance case. They are not Lua/HScript execution or third-party mod compatibility tests.

## Remaining verification

Trace discovery, enable/disable state, load order, asset overrides, script lifecycles, callback names, error propagation and compatibility adapters from the actual source. Document each supported API with its file, signature, example and result.

Test no-mod startup, a minimal valid mod, disabled/enabled state, conflicting resources, missing data and broken scripts. Test Lua and HScript separately, including valid callbacks, syntax/runtime errors and cleanup. Use copies of resources and keep the original assets intact.

Do not describe a runtime as sandboxed without evidence. Do not assume complete Psych or Codename mod compatibility from the presence of adapters. Mod/script runtime results remain **NOT RUN**; follow [TESTING.md](TESTING.md).

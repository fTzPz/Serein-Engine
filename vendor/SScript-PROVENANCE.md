# SScript dependency

Unmodified SScript **7.7.0**, Apache-2.0; original credits and LICENSE are
preserved in `SScript-7.7.0`. Retrieved from the public SScript archive:

https://github.com/CCobaltDev/SScript-Archive/blob/eed92c5108107f0a6a2359a1029dd136ef6817cd/archives/SScript-7%2C7%2C0.zip

Project.xml adds its `src` directory alongside Iris. It does not load the
interactive installation/update macro in the upstream `extraParams.hxml`.
LegacyCompat initializes runtime preprocessor defines in memory before
constructing SScript, without reading or deleting user-profile files.

Psych `.sscript` files run through psychlua.SScriptAdapter with the current
game presets. Codename script files continue to use CodenameScript/Iris.

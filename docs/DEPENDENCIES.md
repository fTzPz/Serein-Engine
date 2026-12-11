# Dependencies

## Source-confirmed inputs

The supplied Project.xml uses Haxe/OpenFL/HaxeFlixel with hxcpp for native Windows output. The original project contains the following immutable Git pins in `tools/dependency-lock.json`:

| Package | Version | Commit |
| --- | --- | --- |
| `lime` | 8.1.2 | `b31d7fc5df298b660e7949845871b930752d875f` |
| `openfl` | 9.5.2 | `b9df4e8d38be928135bb3273ea198b2572e76e5c` |
| `flixel` | 5.6.1 | `0992eb84e4dc1f2857a4a30ddfdb60729727230e` |
| `flixel-addons` | 3.3.2 | `cff2640a6db35544eb3faf3655de5e57a709cc2a` |
| `flxanimate` | 4.0.0 | `768740a56b26aa0c072720e0d1236b94afe68e3e` |
| `linc_luajit` | 1.0.3 | `eae05d794e0cff65fd7400cf3a38361b84c7145a` |
| `funkin.vis` | 0.0.1 | `22b1ce089dd924f15cdc4632397ef3504d464e90` |
| `grig.audio` | 0.0.5 | `cbf91e2180fd2e374924fe74844086aab7891666` |
| `hxcpp` | 4.3.0 | `7239b23e7babd6ea6d72b567c78851fd366a4560` |
| `hscript-iris` | 1.1.3 | `8362d98b910fe394b1def692d0cc9c31aa0752f1` |
| `hxdiscord_rpc` | 1.2.4 | `bff4d27dcf1e02a06b84871cce9fe7d624ff517f` |
| `hxp` | 1.3.0 | `bb21a033bae275c66c1663b02a391589b957b6a5` |
| `tink_core` | 1.26.0 | `ed29a56e13c4e90a0912a63a1aca0ff91eb0f92b` |
| `format` | 3.8.0 | `a19833b2c0d238875b2c720043ffff0a2af55eb1` |
| `hxvlc` | 2.3.1 | `2e5b074f5ce2fab57a11c1d54a46f7773ccc4849` |
| `tjson` | 1.4.0 | `e9f93b9cd98e5becd63d219371d5e395b176e6c1` |
| `flixel-ui` | 2.6.1 | `283413f5b821f2be183ee3f54e91ecf3ca0e90f3` |
| `moonchart` | 0.5.1 | `7b6cbf60847e62bb022f139f568dd7f514a94f7b` |
| `away3d` | 5.1.0 | `13f5b2f4f1e2b4e95ac910a4021f902d8afa83ce` |

The lock also records SHA-256-checked patches for flixel-addons camera compatibility and hxcpp Android alignment, and a hashed Lime native archive. Vendored SScript 7.7.0 and hscript-improved are present in the source. Optional relocated scripting paths must be audited before enabling them.

The supplied library ZIP contains 213 Windows and 11 Android files: Lime/VLC binaries and plugins. It is not a cache of these Haxelib source packages. All 224 entries pass CRC checks; included notices remain intact.

## GitHub setup

The [native build workflow](../BUILDING.md) restores all 19 locked Git revisions and checks the dependency patches. Windows uses the pinned MinGW cross toolchain and Android uses the pinned SDK and NDK. These runners are isolated from personal computers. The source checks exercise Moonchart 0.5.1, HScript Iris 1.1.3 and vendored SScript 7.7.0. The optional relocated libraries remain disabled.

## Historical host setup status

Haxe 4.3.7 Windows binaries were downloaded from the official release, checked against the supplied installer pin, unpacked locally and executed successfully. Neko 2.4.1 and haxelib 4.1.1 version checks also pass. The complete project-dependency/MSVC/SDK environment is not yet configured. Git 2.56.1.windows.2 and GitHub CLI 2.106.1 are available, and local GitHub authentication is complete.

Old setup wrappers request different versions from the lockfile. Resolve those differences before attempting the original native build; do not upgrade everything to current releases. For every configured dependency, record the actual revision, patch hashes, acquisition source, compiler/ABI settings, license and real setup/build result.

Current state: inventory established from source; full dependency configuration and reproducible-build validation pending.

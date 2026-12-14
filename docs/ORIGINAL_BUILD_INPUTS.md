# Original build inputs (2026-12-14)

These owner-supplied files are reference inputs, not verified outputs of the current foundation branch. Keep them out of source control. File titles and displayed version strings may be stale; do not infer upstream ancestry or API compatibility from the title.

| Input | Bytes | SHA-256 | Access status |
|---|---:|---|---|
| [Libraries](https://drive.google.com/file/d/1ezfJxvJDI2ffKA7MP_4_TkypCthUXpkK/view) | 172157383 | `8f755754a17ca65f6f576d9bc38f461094dc71ed7fd4f8db882babedcbe014ab` | Downloaded; SHA-256 matches Drive; all ZIP entries passed CRC |
| [APK](https://drive.google.com/file/d/13OkXYD_AH65uFwheYKmjiYc5aoss8c2C/view) | 966825033 | `e6de5658d4119d8ca88774c060964895772c02d97f088e2a1cc3b89615912f0f` | Drive metadata only; download exceeds connector limit |
| [EXE](https://drive.google.com/file/d/17TSWUHyGnbEp27InXXYRVx6v6T6afeXQ/view) | 845546403 | `641e3aaa6641dc77d03b48c5c42a59dc2f0d3189735251e63604ef9a3179f476` | Drive metadata only; download exceeds connector limit |
| [Full source](https://drive.google.com/file/d/1z3Di2srMh0tMMeweWU_-g4ZuWx6-m9-R/view) | 657074333 | `e75e48e4623f11be1f3bd1f8b73b47146da3c83ea8f0ef7bea28c555734bcb30` | Drive metadata only; download exceeds connector limit |

## Actual library archive inspection

224 ZIP entries; 489163354 uncompressed bytes. No haxelib.json, .current, .dev or hmm.json in archive.

- Windows: libvlc.dll, libvlccore.dll, lime.ndll (PE machine 0x8664, x64), 207 entries under plugins/, license notices.
- Android arm64-v8a: libApplicationMain.so, liblime.so, libc++_shared.so, libvlc.so (ELF64, AArch64).
- Android armeabi-v7a: libApplicationMain.so, liblime.so, libc++_shared.so, libvlc.so (ELF32, ARM).
- Android license notices.

These are compiled native runtime artifacts, not the complete Haxelib source/toolchain required for rebuilding. Do not link or redistribute a mismatched libApplicationMain.so as a new engine build. No binaries executed. APK architecture, signing and version metadata have not been independently inspected.

## Integration checklist

1. Download the originals in a build environment with sufficient storage; verify SHA-256 before extraction.
2. Safely inspect the source archive, without overwriting the checkout. Compare paths and content against develop and the foundation branch. Review changes and preserve existing fixes.
3. Identify actual engine version, ancestry, script API and package identity independently: Project.xml, EngineInfo, MainMenuState, Android manifest, Windows PE version info, git metadata if present. Do not change Android application ID or signing identity without an explicit migration decision.
4. Locate dependency versions, lockfiles, Haxe/hxcpp/Lime/OpenFL/HaxeFlixel and scripting libraries; recover exact source dependencies rather than treating native runtime binaries as Haxelib.
5. Compile and test baseline; then apply foundation changes and verify PC/Android separately. Keep third-party licenses and do not commit supplied third-party game assets.

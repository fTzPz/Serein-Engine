# Building Serein Engine

## GitHub builds for the V-Slice integration

Each link below shows the result for this branch. Download a build only from a completed packaging step. Interactive gameplay and device performance remain unverified.

[Native Windows x64](https://github.com/fTzPz/Serein-Engine/actions/runs/48879824468) · [Android ARM64 + ARMv7](https://github.com/fTzPz/Serein-Engine/actions/runs/48879824367) · [Source and media checks](https://github.com/fTzPz/Serein-Engine/actions/runs/48879471665) · [Инструкция по импорту на русском](docs/VSLICE_RU.md)

The contribution keeps the existing version identifier 2.0.1 (20011). No separate release or public distribution is planned here. The owner will supply any additional 0.8.9 inputs on a separate branch. The current checks cover the contents already in the repository and test fixtures.

## Rebuilding from GitHub

Open the linked Actions run and select **Re-run all jobs** to repeat the same revision. A push to a watched branch with relevant source, workflow or asset changes starts a new build for that revision. See each workflow's path filters for the exact triggers. Manual dispatch from the Actions sidebar requires the workflow on the default branch. The default branch remains untouched.

Both workflows use GitHub-hosted Ubuntu 24.04 runners. Checkout drops Git credentials before the build. No local computer, phone, self-hosted runner or release signing key is needed. The GitHub Actions logs show the exact commands and step exit status. Build report archives contain the revision and target-specific logs. The download links require repository access and expire after five days. Rebuild when expired.

| Target | Build process | Delivery and validation |
| --- | --- | --- |
| [Windows](.github/workflows/serein-windows.yml) | Haxe 4.3.7, Neko 2.4.1, MinGW-w64 and the 19-package lock. Run tools/build_windows_cross.sh. | Standalone ZIP with SereinEngine.exe, DLLs, plugins, assets, mods and notices. Check PE architecture, imports, resources, case collisions and archive hashes. |
| [Android](.github/workflows/serein-android.yml) | Java 17, API 36, NDK r27d and Gradle 8.11.1. Run tools/ci_android.sh per ABI, then package both from this run. | A single debug-signed APK. Verify the signature, game version, DEX classes, both ABI hashes, ARM64 alignment and packaged assets. |
| [Source checks](.github/workflows/serein-checks.yml) | Native kit verification, Haxe, Java, LuaJIT, asset validation and isolated callback tests. | See [testing](docs/TESTING.md) for scope and remaining manual tests. |

Android uses the runner's temporary debug key. A rebuild may have a different certificate. Back up user data before changing installations. Never commit signing keys. The build-only bootstrap skips the unavailable platform-tools download because installation on a connected device is outside this workflow.

The source export intentionally omitted three historical resource paths listed in SOURCE_BUILD.json. The two test-song stems are verified against their original SHA-256 values at their current paths. The omitted kickstarter video remains excluded. The original Codename manifest is preserved. The game project no longer requests the absent assets/atsc_shared folder.

## Historical setup before GitHub builds

At the time of the initial import, there was no compiled Windows x64 game or executable. The recovered source archive passes CRC checks; this is separate from build success.

The supplied source declares version 2.0.1/build 20011. It uses Haxe, OpenFL, HaxeFlixel and hxcpp. The 19 pinned Haxe dependencies are recorded in the supplied `tools/dependency-lock.json`; see [DEPENDENCIES.md](docs/DEPENDENCIES.md).

## Local host and tools

The host is Windows x64, API version 10.0.26300. Git 2.56.1.windows.2 and GitHub CLI 2.106.1 are installed. GitHub CLI and Git are authenticated as fTzPz; source import is complete. Credentials remain in the local credential store, outside the repository.

Official Haxe 4.3.7 Windows binaries were unpacked under the task's `work/toolchain/haxe437/`. The package SHA-256 matched the pin in the supplied installer: `29f7acb0fb9fc66a2b9f6bd9453af3474ccb14ebd9fd0142f351d7311c4010c9`. The compiler returned version 4.3.7 and ran the production startup-helper tests. This did not install a complete native build environment.

Neko 2.4.1 and haxelib 4.1.1 are now available locally and their version commands pass. MSVC, the Windows SDK and project Haxelib dependencies have not yet been configured or verified for the game. Missing PATH entries alone are not proof that a tool is absent from every disk.

## Original build discovery

The archive contains several build wrappers, including `Build-Windows.bat`, `BUILD_SEREIN_WINDOWS.cmd`, `SEREIN_PC_BUILD.ps1` and toolchain installers. They contain historical version/path differences. For example, `INSTALL_LIBRARIES.cmd` requests OpenFL 9.3.3 and flixel-addons 3.2.2, while the lockfile pins OpenFL 9.5.2 and flixel-addons 3.3.2. Do not mix these prescriptions without resolving the discrepancy.

The supplied lockfile-based `Build-Windows.bat` eventually requests:

```text
haxelib run lime build windows -release -64 -DofficialBuild
```

This command is recorded from the source; it has **not** been validated on this host. The wrapper also contains an old final executable-name message, so output paths must be checked against Project.xml and the actual generated files.

## Historical checklist for a separate MSVC build

1. Use the reviewed development checkout; original source and native-library provenance are retained.
2. Resolve the supplied setup-wrapper inconsistencies against the lockfile.
3. Restore the exact dependency commits and declared compatibility patches into an isolated local environment.
4. Configure and verify a Windows x64 C++ compiler, SDK and required runtime tools.
5. Inspect and run the original build command, saving complete stdout/stderr and the real exit code.
6. Verify executable architecture, resources, native DLLs/plugins, licenses and output hashes.
7. Launch and run the baseline manual tests before substantial feature work.

For every attempt, record the source revision, compiler/SDK/dependency versions, working directory, command, timestamp, full log, exit code and output hashes. Preserve compiler errors. A successful build alone does not establish gameplay stability or reproducibility.

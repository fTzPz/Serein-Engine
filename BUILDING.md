# Building Serein Engine

## Current release candidate status

The active source candidate is **2.0.4/build 20014**. The build freeze remains in effect until the owner authorizes compilation. Earlier Windows/Android CI results are historical; they do not prove this revision builds or runs. This candidate has no accepted native packages or device results. Start with [release acceptance](docs/RELEASE_CANDIDATE.md) and the read-only source checks there.

## Historical 2.0.1 recovery and build discovery

The full Windows x64 game has **not been compiled** and no executable has been produced. The recovered source archive passes CRC checks; this is separate from build success.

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

## Next build steps (only after the owner authorizes compilation)

1. Use the reviewed development checkout; original source and native-library provenance are retained.
2. Resolve the supplied setup-wrapper inconsistencies against the lockfile.
3. Restore the exact dependency commits and declared compatibility patches into an isolated local environment.
4. Configure and verify a Windows x64 C++ compiler, SDK and required runtime tools.
5. Inspect and run the original build command, saving complete stdout/stderr and the real exit code.
6. Verify executable architecture, resources, native DLLs/plugins, licenses and output hashes.
7. Launch and run the baseline manual tests before substantial feature work.

For every attempt, record the source revision, compiler/SDK/dependency versions, working directory, command, timestamp, full log, exit code and output hashes. Preserve compiler errors. A successful build alone does not establish gameplay stability or reproducibility.

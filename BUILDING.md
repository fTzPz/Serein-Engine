# Building Serein Engine

## Current build status

**Not attempted.** Neither original archive is available yet. The build entry point, programming language, compiler versions, dependency versions, native toolchain, and required resource layout have not been verified.

There is no validated build command or Windows x64 executable in this repository. Do not treat this document as a completed installation guide.

## Host preflight — 2026-12-11

| Check | Observed result |
| --- | --- |
| Operating system API description | Microsoft Windows 10.0.26300 |
| OS and current process architecture | X64 |
| Git | 2.56.1.windows.2 |
| GitHub CLI | 2.106.1; not authenticated |
| Connected GitHub account | `fTzPz`; repository administration and push permissions confirmed |
| Haxe, haxelib, Neko | Not found on PATH |
| MSVC cl, MSBuild | Not found on PATH |
| 7-Zip CLI | Not found on PATH |
| Standard HaxeToolkit executable paths | Not found |
| Visual Studio Installer vswhere in the two standard Program Files locations | Not found |

A missing PATH entry is not proof that a tool is absent from every disk. These probes do not establish which tools the engine actually requires. No compiler or dependency has been installed.

## Establishing the original build

1. Obtain and fingerprint both archives. Inspect file names and metadata without running included programs.
2. Extract into separate staging directories. Check for paths outside the destination, Windows name collisions, invalid names, and extraction errors. Preserve the archives.
3. Identify the original build documentation, manifests, scripts, lockfiles, submodules, native libraries, and resource directories.
4. Record the exact compiler, SDK, library versions, Git revisions, build flags, and environment variables in [DEPENDENCIES.md](docs/DEPENDENCIES.md).
5. Inspect scripts before executing them. Keep credentials and machine-specific settings outside tracked files.
6. Configure a local dependency environment using the original versions where available. Record every necessary deviation.
7. Run the documented original Windows x64 command. Preserve the full output, command, working directory, timestamps, exit code, and source revision.
8. If it fails, record the real error. Make the smallest reviewed compatibility fix on the development branch and rerun the relevant build.
9. Verify the executable architecture and resource packaging. Launch from a clean test directory.
10. Complete the baseline smoke tests and the applicable [manual tests](docs/TESTING.md).

## Required build record

For each attempt, record the source commit, archive hashes, dependency inventory, host details, complete command, log location, exit code, output files, and output SHA-256 hashes. A successful compiler exit code alone does not establish that the game works.

For a reproducible build, repeat the documented process in a clean environment. Record whether outputs are byte-identical; if they are not, investigate and document the cause rather than claiming reproducibility.

#!/usr/bin/env bash
# Build a real Windows x64 PE from Linux using the pinned, local MinGW toolchain.
set -euo pipefail
SEREIN_BUILD_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$SEREIN_BUILD_ROOT"
source tools/env_windows_cross.sh "${1:-${SEREIN_TOOLS:-$SEREIN_BUILD_ROOT/.toolchain}}"
SEREIN_PYTHON="${SEREIN_PYTHON:-python3}"
mkdir -p validation export/release/windows/obj
exec 9>validation/.windows-native.lock
flock -n 9 || { printf '%s\n' 'Another Windows build owns this generated/object tree.'; exit 2; }
rm -f validation/jslice-windows-success.json validation/windows-verification.json
unset HXCPP_COMPILE_CACHE

# Cross adaptations write these two dependencies. Refuse a shared external
# registration so that a different project or Android build stays untouched.
"$SEREIN_PYTHON" - <<'PY'
from pathlib import Path
root = Path.cwd()
for name in ('lime', 'hxcpp'):
    library = Path((root / '.haxelib' / name / '.dev').read_text().strip()).resolve()
    if not library.is_relative_to(root / '.haxelib'):
        raise SystemExit('Restore a project-local ' + name + ' with tools/setup_deps.py before cross building.')
PY
(
    cd "$(cat .haxelib/hxcpp/.dev)/tools/hxcpp"
    haxe compile.hxml
) > validation/windows-hxcpp-tool.log 2>&1
"$SEREIN_PYTHON" tools/prepare_cross.py > validation/windows-cross-toolchain-prepare.log 2>&1
"$SEREIN_PYTHON" tools/record_windows_dependencies.py > validation/windows-dependency-inputs.log
"$SEREIN_PYTHON" tools/prepare_windows_resources.py > validation/windows-resources.json
"$SEREIN_PYTHON" -c "import sys;sys.path.insert(0,'tools');from record_build_inputs import source_inputs;print(source_inputs()['sha256'])" > validation/windows-inputs-before.txt
haxelib run lime update windows -release -64 -mingw -DofficialBuild > validation/windows-lime-update.log 2>&1
haxe export/release/windows/haxe/release.hxml -D HXCPP_M64 -D mingw -D no-compilation \
    -D no_shared_libs -D no_console -D resourceFile=ApplicationMain.rc > validation/windows-haxe-generation.log 2>&1
"$SEREIN_PYTHON" tools/prepare_windows_resources.py export/release/windows/obj > validation/windows-native-resources.json
"$SEREIN_PYTHON" tools/record_build_inputs.py windows
"$SEREIN_PYTHON" - <<'PY'
import json
from pathlib import Path
before = Path('validation/windows-inputs-before.txt').read_text().strip()
after = json.loads(Path('validation/jslice-build-inputs-windows.json').read_text())['sha256']
if before != after:
    raise SystemExit('Source changed during Lime/Haxe generation; native build cancelled.')
PY
(
    cd export/release/windows/obj
    haxelib run hxcpp Build.xml -Dwindows -Dmingw -DHXCPP_M64 -Dno_shared_libs \
        -Dno_console -DresourceFile=ApplicationMain.rc -DHXCPP_LINK_NO_TOOL_DEPENDS
) > validation/windows-native-build.log 2>&1
"$SEREIN_PYTHON" tools/mark_native_build.py windows
"$SEREIN_PYTHON" tools/stage_windows.py
"$SEREIN_PYTHON" tools/windows_plugins.py export/release/windows/bin --output validation/windows-plugins.json > validation/windows-plugins.log
"$SEREIN_PYTHON" tools/verify_windows_package.py export/release/windows/bin --output validation/windows-verification.json > validation/windows-verification.log
"$SEREIN_PYTHON" tools/package_windows.py
printf '%s\n' 'Compiled, linked and statically verified: export/release/windows/bin/SereinEngine.exe'

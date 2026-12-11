#!/usr/bin/env bash
set -euo pipefail
JSLICE_PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$JSLICE_PROJECT_DIR"
case "${1:-}" in
 windows|android-armv7|android-arm64) ;;
 *) echo 'Expected windows, android-armv7 or android-arm64' >&2;exit 2;;
esac
# Code generation, object compilation and the success record belong to one
# uninterrupted target build. A second job must not rewrite the same tree.
mkdir -p export/build-locks
if command -v flock >/dev/null 2>&1; then
 exec {SEREIN_NATIVE_LOCK_FD}>"export/build-locks/$1.lock"
 if ! flock -n "$SEREIN_NATIVE_LOCK_FD"; then
  echo "A native build for $1 already owns this worktree." >&2
  exit 75
 fi
elif [[ "$1" != windows ]]; then
 echo 'Android native builds require flock (util-linux) for target isolation.' >&2
 exit 1
fi
rm -f "validation/jslice-$1-success.json"
JSLICE_LOG_DIR="${JSLICE_LOG_DIR:-$JSLICE_PROJECT_DIR/export/build-logs}"
mkdir -p "$JSLICE_LOG_DIR"
ulimit -s 65536
if [[ "$1" == windows ]]; then
 JSLICE_HXML=export/release/windows/haxe/release.hxml
else
 JSLICE_HXML=export/release/android/haxe/release.hxml
fi
if ! grep -q '^-D officialBuild$' "$JSLICE_HXML" || ! grep -q '^-D BASE_GAME_FILES$' "$JSLICE_HXML"; then
 echo 'Release HXML must include officialBuild and BASE_GAME_FILES. Regenerate using lime update TARGET -release -DofficialBuild.' >&2
 exit 1
fi
case "$1" in
 windows)
  haxe export/release/windows/haxe/release.hxml -D HXCPP_M64 -D no-compilation > "$JSLICE_LOG_DIR/type-windows.log" 2>&1
  python3 tools/record_build_inputs.py windows
  (cd export/release/windows/obj; HXCPP_COMPILE_THREADS="${HXCPP_COMPILE_THREADS:-4}" haxelib run hxcpp Build.xml -Dwindows -Dmingw -DHXCPP_M64 -Dno_shared_libs -Dno_console -DresourceFile=ApplicationMain.rc -DHXCPP_LINK_NO_TOOL_DEPENDS) > "$JSLICE_LOG_DIR/native-windows.log" 2>&1
  ;;
 android-armv7)
  python3 -c "from pathlib import Path;p=Path('export/release/android/haxe/release.hxml');Path('export/release/android/haxe/armv7.hxml').write_text(p.read_text().replace('-cpp export/release/android/obj','-cpp export/release/android/obj-v7'))"
  haxe export/release/android/haxe/armv7.hxml -D HXCPP_ARMV7 -D no-compilation > "$JSLICE_LOG_DIR/type-armv7.log" 2>&1
  python3 tools/record_build_inputs.py android-armv7
  (cd export/release/android/obj-v7; HXCPP_COMPILE_THREADS="${HXCPP_COMPILE_THREADS:-2}" haxelib run hxcpp Build.xml -Dandroid -DPLATFORM=android-23 -DHXCPP_ARMV7 -DHXCPP_LINK_NO_TOOL_DEPENDS) > "$JSLICE_LOG_DIR/native-armv7.log" 2>&1
  ;;
 android-arm64)
  haxe export/release/android/haxe/release.hxml -D HXCPP_ARM64 -D no-compilation > "$JSLICE_LOG_DIR/type-arm64.log" 2>&1
  python3 tools/record_build_inputs.py android-arm64
  (cd export/release/android/obj; HXCPP_COMPILE_THREADS="${HXCPP_COMPILE_THREADS:-2}" haxelib run hxcpp Build.xml -Dandroid -DPLATFORM=android-23 -DHXCPP_ARM64 -DHXCPP_LINK_NO_TOOL_DEPENDS) > "$JSLICE_LOG_DIR/native-arm64.log" 2>&1
  ;;
 *) echo 'Expected windows, android-armv7 or android-arm64' >&2;exit 2;;
esac
python3 tools/mark_native_build.py "$1"

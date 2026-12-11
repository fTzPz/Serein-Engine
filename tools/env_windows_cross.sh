#!/usr/bin/env bash
# Source this file: source tools/env_windows_cross.sh /absolute/path/to/toolchain
SEREIN_PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
export SEREIN_TOOLS="${1:-${SEREIN_TOOLS:-$SEREIN_PROJECT_DIR/.toolchain}}"
export HAXE_STD_PATH="$SEREIN_TOOLS/haxe-4.3.7/std"
export HAXELIB_PATH="$SEREIN_PROJECT_DIR/.haxelib"
export NEKOPATH="$SEREIN_TOOLS/neko-2.4.1/neko-2.4.1-linux64"
export LD_LIBRARY_PATH="$NEKOPATH${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export MINGW_ROOT="${MINGW_ROOT:-$SEREIN_TOOLS/windows-mingw/system/usr}"
export PATH="$SEREIN_TOOLS/haxe-4.3.7:$NEKOPATH:$MINGW_ROOT/bin:$PATH"
export HXCPP_MINGW_EXE="$MINGW_ROOT/bin/x86_64-w64-mingw32-g++-posix"
export HXCPP_MINGW_RC_EXE="$MINGW_ROOT/bin/x86_64-w64-mingw32-windres"
export HXCPP_CONFIG="$SEREIN_PROJECT_DIR/tools/hxcpp-windows-config.xml"
export HXCPP_COMPILE_THREADS="${HXCPP_COMPILE_THREADS:-4}"

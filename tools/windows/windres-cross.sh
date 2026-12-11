#!/usr/bin/env bash
set -euo pipefail
: "${MINGW_ROOT:?Set MINGW_ROOT to the isolated MinGW installation}"
exec "$MINGW_ROOT/bin/x86_64-w64-mingw32-windres" --preprocessor="$MINGW_ROOT/bin/x86_64-w64-mingw32-gcc-posix" --preprocessor-arg=-E --preprocessor-arg=-xc-header --preprocessor-arg=-DRC_INVOKED "$@"

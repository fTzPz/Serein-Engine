#!/usr/bin/env bash
# Compatibility entry point for the verified Windows x64 cross build.
set -euo pipefail
SEREIN_BUILD_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
exec bash "$SEREIN_BUILD_ROOT/tools/build_windows_cross.sh" "$@"

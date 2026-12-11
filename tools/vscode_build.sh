#!/usr/bin/env bash
# Compatibility for the first editor-workspace build commands.
# All setup, locking, checks and builds live in vscode_task.sh.
set -euo pipefail
SEREIN_LEGACY_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SEREIN_LEGACY_ACTION="${1:-help}"
case "$SEREIN_LEGACY_ACTION" in
    windows) SEREIN_LEGACY_ACTION=build-windows ;;
    android) SEREIN_LEGACY_ACTION=build-android ;;
    check-windows) SEREIN_LEGACY_ACTION=typecheck-windows ;;
    check-android) SEREIN_LEGACY_ACTION=typecheck-android ;;
esac
if [[ -z "${SEREIN_VENV:-}" && -x "$SEREIN_LEGACY_ROOT/.venv/bin/python" ]]; then
    export SEREIN_VENV="$SEREIN_LEGACY_ROOT/.venv"
fi
exec bash "$SEREIN_LEGACY_ROOT/tools/vscode_task.sh" "$SEREIN_LEGACY_ACTION" "${2:-${SEREIN_TOOLS:-.toolchain}}"

#!/usr/bin/env bash
# Task entry point for VS Code on Linux x86-64 / WSL. Paths are arguments,
# never interpolated into a shell command by tasks.json.
set -Eeuo pipefail
SEREIN_TASK_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$SEREIN_TASK_ROOT"
SEREIN_TASK_ACTION="${1:-help}"
SEREIN_TASK_TOOLS="${2:-${SEREIN_TOOLS:-.toolchain}}"

usage() {
    cat <<'TEXT'
Usage: bash tools/vscode_task.sh ACTION TOOLCHAIN_ROOT
Linux x86-64 / WSL actions:
  setup-windows, setup-android, doctor, restore,
  prepare-windows, prepare-android,
  typecheck-windows, typecheck-android,
  generator, options, content, scene, shaders, regressions,
  build-windows, build-android
See README_VSCODE_RU.txt for first-time setup and native Windows/MSVC notes.
TEXT
}

case "$SEREIN_TASK_ACTION" in
    help|-h|--help) usage; exit 0 ;;
    setup-windows|setup-android|doctor|restore|prepare-windows|prepare-android|typecheck-windows|typecheck-android|generator|options|content|scene|shaders|regressions|build-windows|build-android) ;;
    *) usage >&2; exit 2 ;;
esac
if [[ "$(uname -s)" != Linux || "$(uname -m)" != x86_64 ]]; then
    printf '%s\n' 'These tasks use the pinned Linux x86-64 toolchain. On Windows, reopen this folder in WSL; see README_VSCODE_RU.txt.' >&2
    exit 2
fi
if [[ "$SEREIN_TASK_TOOLS" != /* ]]; then
    SEREIN_TASK_TOOLS="$SEREIN_TASK_ROOT/$SEREIN_TASK_TOOLS"
fi
SEREIN_TASK_VENV="${SEREIN_VENV:-$SEREIN_TASK_TOOLS/python}"
if [[ "$SEREIN_TASK_VENV" != /* ]]; then
    SEREIN_TASK_VENV="$SEREIN_TASK_ROOT/$SEREIN_TASK_VENV"
fi

# One task per workspace keeps generated HXML, dependencies and reports coherent.
# Existing native scripts retain their own target-specific build locks.
if [[ "$SEREIN_TASK_ACTION" != doctor ]]; then
    if ! command -v flock >/dev/null; then
        printf '%s\n' 'Install util-linux (flock) before running a build task.' >&2
        exit 2
    fi
    mkdir -p validation
    exec 7>validation/.vscode-task.lock
    flock -n 7 || { printf '%s\n' 'Another Serein VS Code task is running in this workspace.' >&2; exit 2; }
    for SEREIN_TASK_LOCK in validation/.windows-native.lock export/build-locks/android-arm64.lock export/build-locks/android-armv7.lock; do
        if [[ -f "$SEREIN_TASK_LOCK" ]] && ! flock -n "$SEREIN_TASK_LOCK" true; then
            printf 'A native build owns %s; finish it before starting this task.\n' "$SEREIN_TASK_LOCK" >&2
            exit 2
        fi
    done
fi

# Setup can run in a freshly unpacked workspace, before Haxe is available.
case "$SEREIN_TASK_ACTION" in
    setup-windows|setup-android)
        if [[ "$SEREIN_TASK_ACTION" == setup-windows ]]; then
            python3 tools/setup_windows_cross.py --toolchain "$SEREIN_TASK_TOOLS"
        else
            python3 tools/bootstrap_android.py --root "$SEREIN_TASK_TOOLS"
        fi
        if [[ ! -x "$SEREIN_TASK_VENV/bin/python" ]]; then
            python3 -m venv "$SEREIN_TASK_VENV"
        fi
        "$SEREIN_TASK_VENV/bin/python" -m pip install -r tools/requirements-windows.txt -r tools/requirements-android.txt
        ;;
esac

if [[ ! -x "$SEREIN_TASK_TOOLS/haxe-4.3.7/haxe" ]]; then
    printf 'Haxe 4.3.7 was not found in TOOLCHAIN_ROOT: %s\nRun Serein: Install Windows toolchain or Serein: Install Android toolchain first.\n' "$SEREIN_TASK_TOOLS" >&2
    exit 2
fi
if [[ -f "$SEREIN_TASK_VENV/bin/activate" ]]; then
    source "$SEREIN_TASK_VENV/bin/activate"
fi
source tools/env_windows_cross.sh "$SEREIN_TASK_TOOLS"
export HAXELIB_PATH="$SEREIN_TASK_ROOT/.haxelib"
export SEREIN_PYTHON="${SEREIN_PYTHON:-$(command -v python3)}"
case "$SEREIN_TASK_ACTION" in
    *android) source tools/env_android.sh "$SEREIN_TASK_TOOLS" ;;
esac

# Native builders keep detailed logs. Show only diagnostics written by this run,
# so a failure does not appear to succeed or report an unrelated old error.
SEREIN_TASK_STARTED_AT="$("$SEREIN_PYTHON" -c 'import time; print(time.time())')"
show_failure() {
    local SEREIN_TASK_STATUS=$?
    trap - ERR
    printf '\nTask failed (exit %s). Recent diagnostics:\n' "$SEREIN_TASK_STATUS" >&2
    "$SEREIN_PYTHON" - "$SEREIN_TASK_ACTION" "$SEREIN_TASK_STARTED_AT" <<'PY' || true
from pathlib import Path
import re
import sys

action, started = sys.argv[1], float(sys.argv[2])
kind = 'windows' if 'windows' in action else 'android' if 'android' in action else ''
files = list(Path('validation').glob(kind + '*.log')) if kind else []
if kind:
    files += list(Path('validation').glob('type-' + ('windows' if kind == 'windows' else 'arm*') + '.log'))
    files += list(Path('validation').glob('native-' + ('windows' if kind == 'windows' else 'arm*') + '.log'))
files += list(Path('validation/vscode').glob('*.log'))
files = sorted({p for p in files if p.stat().st_mtime >= started}, key=lambda p: p.stat().st_mtime, reverse=True)[:4]
for path in reversed(files):
    print('\n' + str(path), file=sys.stderr)
    text = re.sub(r'\x1b\[[0-9;]*[A-Za-z]', '', path.read_text(errors='replace'))
    print('\n'.join(text.splitlines()[-45:]), file=sys.stderr)
PY
    exit "$SEREIN_TASK_STATUS"
}
trap show_failure ERR

restore_libraries() {
    "$SEREIN_PYTHON" tools/setup_deps.py
    local SEREIN_TASK_HXCPP
    SEREIN_TASK_HXCPP="$(cat .haxelib/hxcpp/.dev)"
    (cd "$SEREIN_TASK_HXCPP/tools/hxcpp" && haxe compile.hxml)
    if [[ "$SEREIN_TASK_ACTION" != setup-android && -x "$HXCPP_MINGW_EXE" ]]; then
        "$SEREIN_PYTHON" tools/prepare_cross.py
    fi
}

graphics_environment() {
    if [[ -z "${GLSLANG_VALIDATOR:-}" ]]; then
        if [[ -x "$SEREIN_TASK_TOOLS/shader-tools/system/usr/bin/glslangValidator" ]]; then
            export GLSLANG_VALIDATOR="$SEREIN_TASK_TOOLS/shader-tools/system/usr/bin/glslangValidator"
        else
            export GLSLANG_VALIDATOR="$(command -v glslangValidator || true)"
        fi
    fi
    if [[ -z "$GLSLANG_VALIDATOR" ]] || ! command -v "$GLSLANG_VALIDATOR" >/dev/null; then
        printf '%s\n' 'glslangValidator is required for graphics checks. Install glslang-tools or set GLSLANG_VALIDATOR; see README_VSCODE_RU.txt.' >&2
        exit 2
    fi
    GLSLANG_VALIDATOR="$(command -v "$GLSLANG_VALIDATOR")"
    export GLSLANG_VALIDATOR
    export PATH="${GLSLANG_VALIDATOR%/*}:$PATH"
    export EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 MESA_GLES_VERSION_OVERRIDE=2.0
}

run_suites() {
    local SEREIN_TASK_REPORT="$1"
    shift
    local -a SEREIN_TASK_SUITES=()
    for SEREIN_TASK_SUITE in "$@"; do
        SEREIN_TASK_SUITES+=(--suite "$SEREIN_TASK_SUITE")
    done
    "$SEREIN_PYTHON" tools/verify_build20006.py "${SEREIN_TASK_SUITES[@]}" --output "validation/vscode/$SEREIN_TASK_REPORT.json"
}

case "$SEREIN_TASK_ACTION" in
    setup-windows|setup-android)
        restore_libraries
        printf '%s\n' 'Pinned tools and Haxe dependencies are ready. Run a typecheck or native build task.'
        ;;
    doctor)
        printf 'Toolchain: %s\nHaxe: ' "$SEREIN_TASK_TOOLS"
        haxe --version
        printf 'Neko: '
        neko -version
        "$SEREIN_PYTHON" - <<'PY'
import importlib.metadata
import platform
print('Python:', platform.python_version())
for distribution in ('Pillow', 'pefile'):
    try:
        print(distribution + ':', importlib.metadata.version(distribution))
    except importlib.metadata.PackageNotFoundError:
        raise SystemExit('Missing ' + distribution + '; install the pinned tools/requirements-*.txt in the toolchain Python environment.')
PY
        haxelib list
        ;;
    restore)
        restore_libraries
        ;;
    prepare-windows|typecheck-windows)
        haxelib run lime update windows -release -64 -mingw -DofficialBuild
        if [[ "$SEREIN_TASK_ACTION" == typecheck-windows ]]; then
            haxe export/release/windows/haxe/release.hxml -D HXCPP_M64 -D mingw --no-output -D message.reporting=classic
        fi
        ;;
    prepare-android|typecheck-android)
        haxelib run lime update android -release -DofficialBuild
        if [[ "$SEREIN_TASK_ACTION" == typecheck-android ]]; then
            haxe export/release/android/haxe/release.hxml -D HXCPP_ARM64 --no-output -D message.reporting=classic
        fi
        ;;
    generator)
        if ! command -v "${SEREIN_FFMPEG:-ffmpeg}" >/dev/null; then
            printf '%s\n' 'The real OGG writer test needs ffmpeg with libvorbis. Install ffmpeg or set SEREIN_FFMPEG.' >&2
            exit 2
        fi
        haxe -cp shared -cp tests --run ChartGeneratorTest
        run_suites generator test_generated_song_writer.py test_song_audio.py
        ;;
    options)
        run_suites options test_settings_dashboard.py
        ;;
    content)
        run_suites content test_content.py test_pslice_song_paths.py test_serein_runtime_regressions.py test_editor_offset_precision.py
        ;;
    scene)
        run_suites scene test_scene_model_selection.py test_scene_md5_animation.py test_scene_animation_clock.py test_scene_modchart_settings.py test_scene_graphics_integration.py
        ;;
    shaders)
        graphics_environment
        run_suites shaders test_mobile_shader.py test_mobile_shader_gles.py test_bundled_runtime_shaders.py test_codename_camera_helpers_gles.py test_runtime_shader_camera.py
        ;;
    regressions)
        graphics_environment
        "$SEREIN_PYTHON" - <<'PY'
import json
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET
build = ET.parse('Project.xml').getroot().find('meta').attrib['build-number']
report = Path('validation') / ('build' + build) / 'tests.json'
if not report.is_file():
    raise SystemExit('The delivered suite list is missing: ' + str(report))
names = [entry['suite'] for entry in json.loads(report.read_text())['suites']]
if not names or len(names) != len(set(names)):
    raise SystemExit('The delivered suite list is empty or contains duplicates.')
arguments = [sys.executable, 'tools/verify_build20006.py', '--output', 'validation/vscode/regressions.json']
for name in names:
    if Path(name).name != name or not name.startswith('test_') or not name.endswith('.py') or not (Path('tools')/name).is_file():
        raise SystemExit('Invalid or missing delivered test suite: ' + str(name))
    arguments.extend(['--suite', name])
raise SystemExit(subprocess.call(arguments))
PY
        ;;
    build-windows)
        bash tools/build_windows_cross.sh "$SEREIN_TASK_TOOLS"
        ;;
    build-android)
        bash tools/build_android.sh debug
        ;;
esac

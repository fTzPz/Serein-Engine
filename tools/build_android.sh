#!/usr/bin/env bash
# Run after bootstrap_android.py and source tools/env_android.sh TOOLCHAIN_ROOT.
set -euo pipefail
SEREIN_BUILD_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$SEREIN_BUILD_ROOT"
SEREIN_BUILD_VARIANT="${1:-debug}"
if [[ "$SEREIN_BUILD_VARIANT" != debug && "$SEREIN_BUILD_VARIANT" != release ]]; then
    echo 'Usage: bash tools/build_android.sh [debug|release]' >&2
    exit 2
fi
python3 - <<'PY'
from pathlib import Path
try:
    import PIL
    from PIL import Image
except ImportError:
    raise SystemExit('Activate a Python virtual environment, then run: python3 -m pip install -r tools/requirements-android.txt')
required = next(line.split('==', 1)[1].strip() for line in Path('tools/requirements-android.txt').read_text().splitlines() if line.startswith('Pillow=='))
if PIL.__version__ != required:
    raise SystemExit('Use an activated Python virtual environment and install the pinned dependency: python3 -m pip install -r tools/requirements-android.txt')
PY
mkdir -p validation
python3 tools/setup_deps.py > validation/android-dependencies.log 2>&1
haxelib run lime update android -release -DofficialBuild > validation/android-lime-update.log 2>&1
haxe export/release/android/haxe/release.hxml -D HXCPP_ARM64 --no-output > validation/android-typecheck.log 2>&1
python3 tools/prepare_android.py > validation/android-lime-native.log 2>&1
export JSLICE_LOG_DIR="$SEREIN_BUILD_ROOT/validation"
bash tools/run_native_target.sh android-arm64 > validation/android-arm64-build.log 2>&1
bash tools/run_native_target.sh android-armv7 > validation/android-armv7-build.log 2>&1
python3 tools/stage_android_libraries.py
python3 tools/assemble_android.py --variant "$SEREIN_BUILD_VARIANT" --output "export/SereinEngine-android-$SEREIN_BUILD_VARIANT.apk" > validation/android-assembly.log 2>&1
python3 tools/verify_android.py "export/SereinEngine-android-$SEREIN_BUILD_VARIANT.apk"

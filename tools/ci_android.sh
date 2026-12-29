#!/usr/bin/env bash
# Called on fresh, separate GitHub-hosted runners for each ABI and for packaging.
set -euo pipefail
case "${1:-}" in arm64|armv7|package) ;; *) exit 2 ;; esac
sdk="$RUNNER_TEMP/sdk"
unset JAVA_HOME
source tools/env_android.sh "$sdk"
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export JSLICE_LOG_DIR="$PWD/validation"
ulimit -s 65536
case "$1" in
  arm64|armv7)
    if [[ "$1" == arm64 ]]; then
      python3 tools/prepare_android.py 2>&1 | tee validation/android-lime-native.log
      cp .haxelib/lime/pinned/ndll/Android/liblime-64.so export/liblime-64.so
    fi
    bash tools/run_native_target.sh "android-$1"
    ;;
  package)
    cp export/liblime-64.so .haxelib/lime/pinned/ndll/Android/liblime-64.so
    python3 tools/prepare_android.py 2>&1 | tee validation/android-lime-native.log
    python3 tools/stage_android_libraries.py
    apk=export/SereinEngine-android-debug.apk
    python3 tools/assemble_android.py --variant debug --output "$apk" 2>&1 | tee validation/android-assembly.log
    python3 tools/verify_android.py "$apk"
    sha256sum "$apk" | tee -a "$GITHUB_STEP_SUMMARY"
    ;;
esac

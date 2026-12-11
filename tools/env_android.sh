#!/usr/bin/env bash
# Source this file: source tools/env_android.sh /absolute/path/to/toolchain
SEREIN_PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
export SEREIN_TOOLS="${1:-${SEREIN_TOOLS:-$SEREIN_PROJECT_DIR/.toolchain}}"
export HAXE_STD_PATH="$SEREIN_TOOLS/haxe-4.3.7/std"
export HAXELIB_PATH="$SEREIN_PROJECT_DIR/.haxelib"
export NEKOPATH="$SEREIN_TOOLS/neko-2.4.1/neko-2.4.1-linux64"
export LD_LIBRARY_PATH="$NEKOPATH${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export PATH="$SEREIN_TOOLS/haxe-4.3.7:$NEKOPATH:$SEREIN_TOOLS/gradle-8.11.1/bin:$PATH"
export ANDROID_SDK_ROOT="$SEREIN_TOOLS/android-sdk"
export ANDROID_SDK="$ANDROID_SDK_ROOT"
export ANDROID_NDK_ROOT="$ANDROID_SDK_ROOT/ndk/27.3.13750724"
export ANDROID_NDK_VERSION="27.3.13750724"
export ANDROID_SETUP="true"
export ANDROID_USER_HOME="$SEREIN_TOOLS/android-user"
export HXCPP_CONFIG="$SEREIN_PROJECT_DIR/tools/hxcpp-android-config.xml"
if [[ -z "${JAVA_HOME:-}" ]]; then
    if [[ -x "$SEREIN_TOOLS/jdk-17/bin/javac" ]]; then
        export JAVA_HOME="$SEREIN_TOOLS/jdk-17"
    else
        SEREIN_JAVA_EXECUTABLE="$(readlink -f "$(command -v java)")"
        export JAVA_HOME="$(dirname -- "$(dirname -- "$SEREIN_JAVA_EXECUTABLE")")"
    fi
fi
export PATH="$JAVA_HOME/bin:$PATH"
export SEREIN_GRADLE="$SEREIN_TOOLS/gradle-8.11.1/bin/gradle"
# Keep Gradle caches and configuration local to the selected toolchain.
export GRADLE_USER_HOME="$SEREIN_TOOLS/gradle-cache"
# Reuse the host's established CA trust when available (including managed proxies).
# Certificate verification remains enabled; no certificates are fetched or invented.
if [[ -z "${SEREIN_JAVA_TRUSTSTORE:-}" && -f /etc/ssl/certs/java/cacerts ]]; then
    export SEREIN_JAVA_TRUSTSTORE=/etc/ssl/certs/java/cacerts
fi

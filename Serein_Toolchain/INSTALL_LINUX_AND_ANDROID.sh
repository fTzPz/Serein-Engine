#!/usr/bin/env bash
# Linux x86_64: official Haxe 4.3.7 + pinned Lime 8.1.2; --android config SDK/NDK/JDK.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
H="${ROOT}/installed/haxe437"; L="${ROOT}/installed/haxelib"
mkdir -p "$H" "$L"
if [[ ! -x "$H/haxe" ]];then
  TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
  curl -fLsS --retry 3 'https://github.com/HaxeFoundation/haxe/releases/download/4.3.7/haxe-4.3.7-linux64.tar.gz' -o "$TMP/haxe.tar.gz"
  mkdir -p "$TMP/unpack"; tar xzf "$TMP/haxe.tar.gz" -C "$TMP/unpack"
  FOUND="$(find "$TMP/unpack" -type f -name haxe -print -quit)"
  test -n "$FOUND"
  cp -a "$(dirname "$FOUND")/." "$H/"
fi
export HAXEPATH="$H" HAXELIB_PATH="$L" PATH="$H:$PATH"
test "$(haxe -version)" = '4.3.7'
haxelib setup "$L"
haxelib install lime 8.1.2 --always
haxelib set lime 8.1.2
if [[ "${1:-}" == '--android' ]];then
  : "${JAVA_HOME:?JDK 17 JAVA_HOME required}"
  : "${ANDROID_SDK_ROOT:?Android Studio SDK with command-line tools required}"
  "$JAVA_HOME/bin/javac" -version 2>&1 | grep 'javac 17\.'
  S="$(find "$ANDROID_SDK_ROOT/cmdline-tools" -name sdkmanager -type f -print -quit)"
  test -n "$S"
  "$S" --sdk_root="$ANDROID_SDK_ROOT" --install 'platforms;android-36' 'build-tools;36.0.0' 'platform-tools' 'ndk;27.3.13750724'
  haxelib run lime config ANDROID_SDK "$ANDROID_SDK_ROOT"
  haxelib run lime config ANDROID_NDK_ROOT "$ANDROID_SDK_ROOT/ndk/27.3.13750724"
  haxelib run lime config JAVA_HOME "$JAVA_HOME"
  haxelib run lime config ANDROID_SETUP true
fi
echo 'Haxe 4.3.7 and Lime installed on this Linux host. Native builds are NOT implied.'

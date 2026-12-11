#!/usr/bin/env bash
# Isolated build prerequisites; retain the environment's signed Ubuntu sources.
set -euo pipefail
JSLICE_TOOLS="${JSLICE_TOOLS:-/tmp/jslice-v2-toolchains}"
mkdir -p "$JSLICE_TOOLS/apt-lists/partial" "$JSLICE_TOOLS/debs/partial"
cd "$JSLICE_TOOLS/debs"
JSLICE_APT=(-o APT::Sandbox::User=root -o "Dir::State::lists=$JSLICE_TOOLS/apt-lists" -o "Dir::Cache::archives=$JSLICE_TOOLS/debs")
apt-get "${JSLICE_APT[@]}" update
apt-get "${JSLICE_APT[@]}" download neko libneko2 libgc1 libpcre3 glslang-tools spirv-tools \
 gcc-mingw-w64-x86-64-posix g++-mingw-w64-x86-64-posix gcc-mingw-w64-x86-64-posix-runtime \
 mingw-w64-x86-64-dev mingw-w64-common binutils-mingw-w64-x86-64 gcc-mingw-w64-base \
 openjdk-17-jdk-headless openjdk-17-jre-headless
if [[ -L "$JSLICE_TOOLS/system/usr/lib/jvm/java-17-openjdk-amd64" ]]; then
 unlink "$JSLICE_TOOLS/system/usr/lib/jvm/java-17-openjdk-amd64"
fi
for package in *.deb; do dpkg-deb -x "$package" "$JSLICE_TOOLS/system"; done

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mode=--export-debug
if [ "${1:-}" = "--release" ]; then
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?Set release signing key path}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Set signing key alias}"
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Set signing key password}"
  mode=--export-release
fi
mkdir -p build
"$GODOT" --headless --editor --path . --import --quit
rm -f build/FC_Custom_Arena.apk
"$GODOT" --headless --path . "$mode" Android build/FC_Custom_Arena.apk
test -s build/FC_Custom_Arena.apk
printf 'Created %s/build/FC_Custom_Arena.apk\n' "$PWD"

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
SAVE_ROOT="$(mktemp -d)"
trap 'rm -rf "$SAVE_ROOT"' EXIT
export XDG_DATA_HOME="$SAVE_ROOT"
export FCA_TEST_MODE=1
unset FCA_TEST_RESTART || true
"$GODOT" --headless --editor --path . --import --quit
"$GODOT" --headless --path . res://tests/phase10_test.tscn
FCA_TEST_RESTART=1 "$GODOT" --headless --path . res://tests/phase10_test.tscn

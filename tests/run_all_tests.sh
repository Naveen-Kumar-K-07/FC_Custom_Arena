#!/usr/bin/env bash
# Linux / WSL (Godot 4.8, Python 3, Bash and GNU coreutils).
# Every individual suite uses isolated temporary saves.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
export GODOT
command -v "$GODOT" >/dev/null || { echo "Godot 4.8 is required. Set GODOT to the executable path."; exit 1; }
command -v python3 >/dev/null
command -v timeout >/dev/null
export FCA_LAN_PORT="${FCA_LAN_PORT:-24567}"
ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
for phase in $(seq 1 10); do
  printf '\n========== Phase %s =========\n' "$phase"
  if [ "$phase" = 1 ]; then
    python3 tests/test_database.py
    XDG_DATA_HOME="$ROOT/phase1" timeout 90s "$GODOT" --headless --editor --path . --import --quit
    XDG_DATA_HOME="$ROOT/phase1" timeout 60s "$GODOT" --headless --path . --quit-after 12
    echo "PASS: Phase 1 main menu launch and database test"
  else
    timeout 155s bash "tests/run_phase${phase}_tests.sh"
  fi
done
echo
echo "All 10 phase suites passed."

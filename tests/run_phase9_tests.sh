#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
ROOT="$(mktemp -d)"
PORT="${FCA_LAN_PORT:-24567}"
mkdir -p "$ROOT/host" "$ROOT/guest" "$ROOT/sync"
host_pid=""
guest_pid=""
cleanup() {
  if [ -n "$host_pid" ]; then kill "$host_pid" 2>/dev/null || true; fi
  if [ -n "$guest_pid" ]; then kill "$guest_pid" 2>/dev/null || true; fi
  rm -rf "$ROOT"
}
trap cleanup EXIT
export FCA_TEST_MODE=1 FCA_LAN_SYNC="$ROOT/sync" FCA_LAN_PORT="$PORT"
unset FCA_TEST_RESTART || true
XDG_DATA_HOME="$ROOT/host" "$GODOT" --headless --editor --path . --import --quit
FCA_LAN_ROLE=HOST XDG_DATA_HOME="$ROOT/host" timeout 110s "$GODOT" --headless --path . res://tests/phase9_peer_test.tscn >"$ROOT/host.log" 2>&1 &
host_pid=$!
FCA_LAN_ROLE=GUEST XDG_DATA_HOME="$ROOT/guest" timeout 110s "$GODOT" --headless --path . res://tests/phase9_peer_test.tscn >"$ROOT/guest.log" 2>&1 &
guest_pid=$!
set +e
wait "$host_pid"; hr=$?
wait "$guest_pid"; gr=$?
set -e
host_pid=""
guest_pid=""
cat "$ROOT/host.log"
cat "$ROOT/guest.log"
echo "Phase 9 peer exit codes: host=$hr guest=$gr"
[ "$hr" -eq 0 ] && [ "$gr" -eq 0 ]

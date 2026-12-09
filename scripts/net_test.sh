#!/usr/bin/env bash
# v0.11 co-op loopback test: a host and a client Godot on 127.0.0.1.
# Usage: GODOT=/path/to/godot bash scripts/net_test.sh [port] [extra args for both, e.g. --shotdir=/abs]
# Set NET_GUI=1 to run with a window (for screenshots, e.g. under xvfb-run).
set -u
cd "$(dirname "$0")/../game"
PORT="${1:-7781}"
shift || true
HEADLESS="--headless"
[ "${NET_GUI:-0}" = "1" ] && HEADLESS=""
LOG=$(mktemp -d)
$GODOT $HEADLESS res://main.tscn -- --run=res://tests/net_loop.gd --role=host --port=$PORT "$@" > "$LOG/host.log" 2>&1 &
HPID=$!
for i in $(seq 1 300); do
  grep -q "NET HOSTING" "$LOG/host.log" && break
  sleep 1
done
$GODOT $HEADLESS res://main.tscn -- --run=res://tests/net_loop.gd --role=client --port=$PORT "$@" > "$LOG/client.log" 2>&1
CRC=$?
wait $HPID
HRC=$?
grep -E "PASS|FAIL|NET RESULT|SHOT|SCRIPT ERROR" "$LOG/host.log" "$LOG/client.log"
echo "logs: $LOG  host=$HRC client=$CRC"
[ $HRC -eq 0 ] && [ $CRC -eq 0 ]

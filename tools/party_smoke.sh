#!/usr/bin/env bash
# Parties over a real connection (Mike, Dec 27), three games on one computer:
#   Ann opens a party by address, Ben and Cid join it, Ann hands the lead to
#   Ben, Ben hosts a lobby. Ann and Cid must follow on their own, all three
#   play a short match on one team, and agree on its result.
#
# Usage: tools/party_smoke.sh [godot-binary]
set -euo pipefail
GODOT="${1:-${GODOT:-godot}}"
cd "$(dirname "$0")/.."
PORT="${PORT:-27795}"
PARTY_PORT=$((PORT + 1))
LOG_DIR="$(mktemp -d)"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

common=(--party-port="$PARTY_PORT" --party-ready --quit-on-result)
timeout 180 "$GODOT" --headless --path . -- --party-open --name=Ann --party-promote=Ben "${common[@]}" >"$LOG_DIR/ann.log" 2>&1 &
ANN=$!
for _ in $(seq 1 60); do
  grep -q '^\[party\] \*Ann' "$LOG_DIR/ann.log" 2>/dev/null && break
  sleep 0.5
done
timeout 180 "$GODOT" --headless --path . -- --party-join=127.0.0.1 --name=Ben --party-host=3 --port="$PORT" \
  --time-limit=1 --sim-speed=3 "${common[@]}" >"$LOG_DIR/ben.log" 2>&1 &
BEN=$!
timeout 180 "$GODOT" --headless --path . -- --party-join=127.0.0.1 --name=Cid "${common[@]}" >"$LOG_DIR/cid.log" 2>&1 &
CID=$!
RC=0
for p in $ANN $BEN $CID; do wait "$p" || RC=$?; done

fail() { echo "FAIL: $1 (logs in $LOG_DIR)"; tail -n 15 "$LOG_DIR"/*.log; exit 1; }
[[ "$RC" == 0 ]] || fail "a game ended with exit code $RC"
grep -q "SCRIPT ERROR" "$LOG_DIR"/*.log && fail "script errors"
for who in ann cid; do
  [[ "$(grep -c '^\[party\] following Ben' "$LOG_DIR/$who.log")" == 1 ]] || fail "$who did not follow Ben exactly once"
done
for who in ann ben cid; do
  grep -q '^\[party\].*\*Ben' "$LOG_DIR/$who.log" || fail "$who does not see Ben as the leader"
  # The host's party sits together: seats 0 to 2, all on the first team.
  grep -q '^\[match\] started seat=[0-2] ' "$LOG_DIR/$who.log" || fail "$who does not sit with the party"
done
[[ "$(grep -h '^RESULT' "$LOG_DIR"/*.log | grep -o 'hash=[^ ]*' | sort | uniq -c | awk '{print $1}')" == 3 ]] || fail "different results"
grep -h '^RESULT' "$LOG_DIR"/*.log
echo "PASS: the party followed its new leader into a match"

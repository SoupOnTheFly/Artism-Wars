#!/usr/bin/env bash
# Stage 5 rejoin check (GDD 20, 23): a guest drops at 10 s of match time,
# a Moderate bot takes the seat after 15 s, then the guest reconnects with
# its saved session token, reclaims the seat and must agree with the host
# on every later checkpoint and the final result and hash.
#
# Usage: tools/rejoin_smoke.sh [godot-binary]
set -euo pipefail
GODOT="${1:-${GODOT:-godot}}"
cd "$(dirname "$0")/.."
PORT="${PORT:-27779}"
LOG_DIR="$(mktemp -d)"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

"$GODOT" --headless --path . -- --host --port="$PORT" --name=Host --auto-art --auto-tents=2 \
  --time-limit=2 --sim-speed="${SIM_SPEED:-2}" --quit-on-result >"$LOG_DIR/host.log" 2>&1 &
HOST_PID=$!
for _ in $(seq 1 60); do
  grep -q "Hosting on UDP port" "$LOG_DIR/host.log" 2>/dev/null && break
  sleep 0.5
done
"$GODOT" --headless --path . -- --join=127.0.0.1 --port="$PORT" --name=Guest --auto-art --auto-tents=2 \
  --drop-at=10 >"$LOG_DIR/client1.log" 2>&1 || true
# Wait for the takeover bot (15 s of match time after the drop).
for _ in $(seq 1 120); do
  grep -q "^\[takeover\]" "$LOG_DIR/host.log" 2>/dev/null && break
  sleep 0.5
done
sleep 1   # rejoin a little after the takeover (16 s or more after the drop)
"$GODOT" --headless --path . -- --join=127.0.0.1 --port="$PORT" --name=Guest --auto-art \
  --quit-on-result >"$LOG_DIR/client2.log" 2>&1 &
CLIENT_PID=$!
CLIENT_RC=0; wait "$CLIENT_PID" || CLIENT_RC=$?
HOST_RC=0; wait "$HOST_PID" || HOST_RC=$?

fail() { echo "FAIL: $1 (logs in $LOG_DIR)"; tail -15 "$LOG_DIR/host.log"; tail -15 "$LOG_DIR/client2.log"; exit 1; }
grep -q "^\[dropped\]" "$LOG_DIR/client1.log" || fail "the first guest never dropped"
DROP=$(grep "^\[drop\]" "$LOG_DIR/host.log" | head -1 | sed 's/.*tick //')
TAKE=$(grep "^\[takeover\]" "$LOG_DIR/host.log" | head -1 | sed 's/.*tick //')
REJOIN=$(grep "^\[rejoin\]" "$LOG_DIR/host.log" | head -1 | sed 's/.*tick //')
[[ -n "$DROP" && -n "$TAKE" && -n "$REJOIN" ]] || fail "missing drop, takeover or rejoin on the host"
(( TAKE - DROP == 300 )) || fail "takeover came $((TAKE - DROP)) ticks after the drop, expected 300"
(( REJOIN - DROP >= 320 )) || fail "rejoined after only $((REJOIN - DROP)) ticks, expected 16 s or more"
HOST_LINE=$(grep '^RESULT' "$LOG_DIR/host.log" || true)
CLIENT_LINE=$(grep '^RESULT' "$LOG_DIR/client2.log" || true)
echo "host:   $HOST_LINE"
echo "client: $CLIENT_LINE"
echo "drop $DROP, takeover $TAKE, rejoin $REJOIN"
field() { echo "$1" | tr ' ' '\n' | grep "^$2=" | cut -d= -f2; }
[[ -n "$HOST_LINE" && -n "$CLIENT_LINE" ]] || fail "missing RESULT line"
for f in outcome tick hash; do
  [[ "$(field "$HOST_LINE" $f)" == "$(field "$CLIENT_LINE" $f)" ]] || fail "$f differs"
done
[[ "$(field "$CLIENT_LINE" matches)" == "true" && "$(field "$CLIENT_LINE" mismatches)" == "0" ]] || fail "rejoined client disagreed with the host"
[[ "$(field "$CLIENT_LINE" checkpoints)" -ge 1 ]] || fail "rejoined client verified no checkpoints"
[[ "$CLIENT_RC" == 0 && "$HOST_RC" == 0 ]] || fail "exit codes client $CLIENT_RC, host $HOST_RC"
grep -q '^\[art\] seat 0' "$LOG_DIR/client2.log" || fail "the rejoined guest did not get the host's drawings"
echo "PASS: the guest reclaimed its seat and agrees with the host"

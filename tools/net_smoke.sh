#!/usr/bin/env bash
# Stage 1 exit check: two headless clients connect over ENet on localhost,
# each buys Army Tents, the host plays a timed match at accelerated speed,
# and both print a RESULT line. Passes when the client's replay of the
# host's command log matches every checkpoint and the final result.
#
# Usage: tools/net_smoke.sh [godot-binary]   (default: godot on PATH)
set -euo pipefail
GODOT="${1:-${GODOT:-godot}}"
cd "$(dirname "$0")/.."
PORT="${PORT:-27777}"
LOG_DIR="$(mktemp -d)"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

# PRESET=mixed runs the 2v3 lobby preset (host and guest vs three bots).
EXTRA=()
CEXTRA=()
[[ -n "${PRESET:-}" ]] && EXTRA+=(--preset="$PRESET")
# WAVES=easy,10 has both players defend together against boss waves.
[[ -n "${WAVES:-}" ]] && EXTRA+=(--waves="$WAVES")
# MAP=lanes3 plays on that map; the guest sends its troops down lane 1.
if [[ -n "${MAP:-}" ]]; then EXTRA+=(--map="$MAP"); [[ "$MAP" == lanes* ]] && CEXTRA+=(--auto-lane=1); fi
# MONSTERS=1 plays with neutral monsters.
[[ -n "${MONSTERS:-}" ]] && EXTRA+=(--monsters)
# SPAWNS_OFF=1 has the guest stop its first painting from sending troops.
[[ -n "${SPAWNS_OFF:-}" ]] && CEXTRA+=(--auto-spawns-off=1)
# FAMILIES=1 has each player bring three unlockable families.
if [[ -n "${FAMILIES:-}" ]]; then EXTRA+=(--loadout=soup,bees,dogs); CEXTRA+=(--loadout=ghosts,snow,balloons); fi
# DRAFT=1 has everyone pick families in turns before the match (and before a rematch).
if [[ -n "${DRAFT:-}" ]]; then EXTRA+=(--draft --auto-draft); CEXTRA+=(--auto-draft); fi
# REMATCHES=N plays N rematches; every result must agree.
if [[ -n "${REMATCHES:-}" ]]; then EXTRA+=(--rematches="$REMATCHES"); CEXTRA+=(--rematches="$REMATCHES"); fi
"$GODOT" --headless --path . -- --host --port="$PORT" --name=Host --auto-art --vote-art --auto-tents=3 --say="hello guest" --say-after="gg" "${EXTRA[@]}" \
  --time-limit="${TIME_LIMIT:-2}" --sim-speed="${SIM_SPEED:-4}" --quit-on-result >"$LOG_DIR/host.log" 2>&1 &
HOST_PID=$!
# Start the client once the host is listening (slow CI machines).
for _ in $(seq 1 60); do
  grep -q "Hosting on UDP port" "$LOG_DIR/host.log" 2>/dev/null && break
  sleep 0.5
done
"$GODOT" --headless --path . -- --join=127.0.0.1 --port="$PORT" --name=Guest --auto-art --vote-art --auto-tents=2 --say="hello host" "${CEXTRA[@]}" \
  --quit-on-result >"$LOG_DIR/client.log" 2>&1 &
CLIENT_PID=$!

CLIENT_RC=0; wait "$CLIENT_PID" || CLIENT_RC=$?
HOST_RC=0; wait "$HOST_PID" || HOST_RC=$?
HOST_LINE=$(grep '^RESULT' "$LOG_DIR/host.log" | tail -1 || true)
CLIENT_LINE=$(grep '^RESULT' "$LOG_DIR/client.log" | tail -1 || true)
WANT=$(( ${REMATCHES:-0} + 1 ))
if [[ "$(grep -c '^RESULT' "$LOG_DIR/host.log")" != "$WANT" || "$(grep -c '^RESULT' "$LOG_DIR/client.log")" != "$WANT" ]]; then
  echo "FAIL: expected $WANT results on each side (logs in $LOG_DIR)"
  echo "--- host log"; tail -20 "$LOG_DIR/host.log"; echo "--- client log"; tail -20 "$LOG_DIR/client.log"; exit 1
fi
if grep '^RESULT' "$LOG_DIR/client.log" | grep -qv 'matches=true'; then
  echo "FAIL: a client result disagreed with the host (logs in $LOG_DIR)"; exit 1
fi
echo "host:   $HOST_LINE"
echo "client: $CLIENT_LINE"
field() { echo "$1" | tr ' ' '\n' | grep "^$2=" | cut -d= -f2; }
if [[ -z "$HOST_LINE" || -z "$CLIENT_LINE" ]]; then
  echo "FAIL: missing RESULT line (rc client $CLIENT_RC, host $HOST_RC)"
  echo "--- host log"; tail -20 "$LOG_DIR/host.log"; echo "--- client log"; tail -20 "$LOG_DIR/client.log"; exit 1
fi
for f in outcome winner reason tick hash tents; do
  if [[ "$(field "$HOST_LINE" $f)" != "$(field "$CLIENT_LINE" $f)" ]]; then
    echo "FAIL: $f differs (logs in $LOG_DIR)"; exit 1
  fi
done
if [[ "$(field "$CLIENT_LINE" matches)" != "true" || "$(field "$CLIENT_LINE" mismatches)" != "0" ]]; then
  echo "FAIL: client replay disagreed with host (logs in $LOG_DIR)"; exit 1
fi
if [[ "$(field "$CLIENT_LINE" checkpoints)" -lt 1 ]]; then
  echo "FAIL: client verified no checkpoints (logs in $LOG_DIR)"; exit 1
fi
TENTS="$(field "$HOST_LINE" tents)"
if [[ -z "${PRESET:-}${WAVES:-}" && "$TENTS" != "3/2" ]]; then
  echo "FAIL: expected host 3 Tents and guest 2 Tents (logs in $LOG_DIR)"; exit 1
fi
if [[ -n "${PRESET:-}${WAVES:-}" && "${TENTS%%/*}" != "5" ]]; then
  echo "FAIL: expected 5 Tents on the human team, got $TENTS (logs in $LOG_DIR)"; exit 1
fi
if [[ "$CLIENT_RC" != 0 || "$HOST_RC" != 0 ]]; then
  echo "FAIL: exit codes client $CLIENT_RC, host $HOST_RC (logs in $LOG_DIR)"; exit 1
fi
# Each side drew its own troops; both must see both seats' drawings.
for side in host client; do
  if [[ "$(grep -o '^\[art\] seat [0-9]*' "$LOG_DIR/$side.log" | sort -u | wc -l)" != 2 ]]; then
    echo "FAIL: the $side did not get both players' drawings (logs in $LOG_DIR)"; exit 1
  fi
  if [[ "$(grep '^\[art\] seat [0-9]*: lead$' "$LOG_DIR/$side.log" | sort -u | wc -l)" != 2 ]]; then
    echo "FAIL: the $side did not get both players' own Artists (logs in $LOG_DIR)"; exit 1
  fi
done
# Chat reaches both, during the match and on the statistics page, and both
# counted the same MVP.
for side in host client; do
  for line in "seat [0-9]*: hello guest" "seat [0-9]*: hello host" "seat 0: gg"; do
    if ! grep -q "^\[chat\] $line" "$LOG_DIR/$side.log"; then
      echo "FAIL: the $side did not see the chat line '$line' (logs in $LOG_DIR)"; exit 1
    fi
  done
done
if [[ "$(grep '^\[mvp\]' "$LOG_DIR/host.log")" != "$(grep '^\[mvp\]' "$LOG_DIR/client.log")" ]]; then
  echo "FAIL: different MVPs (logs in $LOG_DIR)"; exit 1
fi
# Both voted in the Gallery of Shame and saw the same count.
if [[ "$(grep -c '^\[gallery\]' "$LOG_DIR/host.log")" != "$WANT" || "$(grep '^\[gallery\]' "$LOG_DIR/host.log")" != "$(grep '^\[gallery\]' "$LOG_DIR/client.log")" ]]; then
  echo "FAIL: the Gallery of Shame's votes differ (logs in $LOG_DIR)"; exit 1
fi
grep '^\[gallery\]' "$LOG_DIR/host.log"
if [[ -n "${DRAFT:-}" ]]; then
  if [[ "$(grep -c '^\[draft\]' "$LOG_DIR/host.log")" != "$WANT" || "$(grep '^\[draft\]' "$LOG_DIR/host.log")" != "$(grep '^\[draft\]' "$LOG_DIR/client.log")" ]]; then
    echo "FAIL: the drafts differ (logs in $LOG_DIR)"; exit 1
  fi
  grep '^\[draft\]' "$LOG_DIR/host.log"
fi
if grep -l "SCRIPT ERROR" "$LOG_DIR"/*; then echo "FAIL: script errors"; exit 1; fi
echo "PASS: both clients agree on result and state hash ($CLIENT_RC/$HOST_RC)"

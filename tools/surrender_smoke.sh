#!/usr/bin/env bash
# Surrender and leaving over a real connection (Mike, Dec 22):
#   vote   host and guest on one team; the guest asks, the host agrees
#   refuse the host says no; the match goes on (until the host leaves)
#   guest  the guest leaves; the match goes on and a bot takes the seat
#   host   the host leaves; the guest's session ends
# Two matches run at a time (ports PORT to PORT+3): four at once starve a
# 4-core machine while loading, and at more than double speed a guest there
# falls behind until its connection times out.
#
# Usage: tools/surrender_smoke.sh [godot-binary]
set -euo pipefail
GODOT="${1:-${GODOT:-godot}}"
cd "$(dirname "$0")/.."
PORT="${PORT:-27785}"
LOG_DIR="$(mktemp -d)"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

# play NAME PORT "host flags" "guest flags"
play() {
  "$GODOT" --headless --path . -- --host --port="$2" --name=Host --preset=mixed --time-limit=2 --sim-speed=2 --quit-on-result $3 >"$LOG_DIR/$1.host" 2>&1 &
  local host=$!
  for _ in $(seq 1 60); do
    grep -q "Hosting on UDP port" "$LOG_DIR/$1.host" 2>/dev/null && break
    sleep 0.5
  done
  timeout 120 "$GODOT" --headless --path . -- --join=127.0.0.1 --port="$2" --name=Guest --quit-on-result $4 >"$LOG_DIR/$1.guest" 2>&1 || true
  wait "$host" || true
}
play vote   "$PORT"         "--auto-vote=yes" "--surrender-at=61" &
play refuse "$((PORT + 1))" "--auto-vote=no --leave-at=70" "--surrender-at=61" &
wait
play guest  "$((PORT + 2))" "--leave-at=30" "--leave-at=12" &
play host   "$((PORT + 3))" "--leave-at=12" "" &
wait

fail() { echo "FAIL: $1 (logs in $LOG_DIR)"; tail -n 12 "$LOG_DIR/$2.host" "$LOG_DIR/$2.guest"; exit 1; }
for side in host guest; do
  grep -q '^RESULT.*outcome=win winner=1 reason=surrender.*matches=true.*mismatches=0' "$LOG_DIR/vote.$side" || fail "the $side saw no surrender" vote
  if grep -q '^RESULT' "$LOG_DIR/refuse.$side"; then fail "a refused vote ended the match for the $side" refuse; fi
  grep -q '^\[vote\] failed 1/2' "$LOG_DIR/refuse.$side" || fail "the $side was not told that the vote failed" refuse
done
grep -q '^\[left\]' "$LOG_DIR/guest.guest" || fail "the guest did not leave" guest
grep -q '^\[takeover\]' "$LOG_DIR/guest.host" || fail "no bot replaced the guest" guest
grep -q '^\[left\] tick 6' "$LOG_DIR/guest.host" || fail "the host's match did not go on" guest
grep -q '^\[left\]' "$LOG_DIR/host.host" || fail "the host did not leave" host
grep -q 'The host left' "$LOG_DIR/host.guest" || fail "the guest was not told that the host left" host
if grep -l "SCRIPT ERROR" "$LOG_DIR"/*; then fail "script errors" vote; fi
echo "PASS: surrender votes and leaving work for host and guest"

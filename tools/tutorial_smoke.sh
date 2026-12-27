#!/usr/bin/env bash
# Plays the tutorial match by pressing whatever its hints point at, then lets
# it run on: every lesson must be reached and the match must be won.
#
# Usage: tools/tutorial_smoke.sh [godot-binary]
set -euo pipefail
GODOT="${1:-${GODOT:-godot}}"
cd "$(dirname "$0")/.."
LOG="$(mktemp)"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
timeout 300 "$GODOT" --headless --path . -- --tutorial=auto --sim-speed=20 --mute --quit-on-result >"$LOG" 2>&1 || true
grep -E "^\[tutorial\]|^RESULT|SCRIPT ERROR" "$LOG" || true
if grep -q "SCRIPT ERROR" "$LOG" || ! grep -q "^\[tutorial\] done" "$LOG" || ! grep -q "^RESULT .*winner=0" "$LOG"; then
  echo "FAIL: the tutorial did not run to the end"
  exit 1
fi
echo "OK"

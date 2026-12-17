#!/usr/bin/env bash
# Pre-flight check: can AXe send input on this runner, and which route works?
# Prints short JSON receipts to the job log. Never fails the job.
set -uo pipefail
: "${UDID:?}"
run() { # label, command...
  local label=$1; shift
  echo "[diag] --- $label"
  "$@" 2>&1 | head -c 900
  echo
  echo "[diag] exit=${PIPESTATUS[0]}"
}
echo "[diag] axe: $(axe --version 2>&1 | head -2 | tr '\n' ' ')"
echo "[diag] xcode: $(xcodebuild -version 2>/dev/null | head -2 | tr '\n' ' ')"
echo "[diag] sim: $(xcrun simctl list devices | grep -i "$UDID" || true)"
echo "[diag] runtimes: $(xcrun simctl list runtimes | tr '\n' ' ' | head -c 700)"
echo "[diag] frontmost/ui: $(pgrep -x Simulator >/dev/null && echo 'Simulator.app running' || echo 'no Simulator.app')"

run "doctor" axe doctor --udid "$UDID" --output json
run "describe-ui" axe describe-ui --udid "$UDID" --output json
run "tap coordinates (default)" axe tap -x 196 -y 667 --udid "$UDID" --output json
run "tap coordinates (simulator style)" axe tap -x 196 -y 667 --tap-style simulator --udid "$UDID" --output json
run "tap coordinates (physical style)" axe tap -x 196 -y 667 --tap-style physical --udid "$UDID" --output json
run "tap by label (agent mode)" axe tap --agent --label-contains '둘러보기' --udid "$UDID" --output json
echo "[diag] --- opening Simulator.app and retrying"
open -a Simulator --args -CurrentDeviceUDID "$UDID" 2>&1 | head -3
sleep 12
run "tap coordinates (after Simulator.app)" axe tap -x 196 -y 667 --udid "$UDID" --output json
run "describe-ui (after Simulator.app)" axe describe-ui --udid "$UDID" --output json
python3 scripts/ios/screen.py "${RUNNER_TEMP:-/tmp}/diag" 90 2>&1 | head -3
echo "[diag] done"
exit 0

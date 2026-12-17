#!/usr/bin/env bash
# Pre-flight check: is the simulator able to answer AXe, and what runtimes are installed?
# Read-only: it sends no input, so the app stays exactly where run_agent.sh put it.
# Prints short receipts to the job log. Never fails the job.
set -uo pipefail
: "${UDID:?}"
run() {
  local label=$1; shift
  echo "[diag] --- $label"
  "$@" 2>&1 | head -c 700
  echo
  echo "[diag] exit=${PIPESTATUS[0]}"
}
echo "[diag] axe: $(axe --version 2>&1 | head -2 | tr '\n' ' ')"
echo "[diag] xcode: $(xcodebuild -version 2>/dev/null | head -2 | tr '\n' ' ')"
echo "[diag] sim: $(xcrun simctl list devices | grep -i "$UDID" || true)"
echo "[diag] runtimes: $(xcrun simctl list runtimes | tr '\n' ' ' | head -c 500)"
echo "[diag] frontmost/ui: $(pgrep -x Simulator >/dev/null && echo 'Simulator.app running' || echo 'no Simulator.app')"
# Simulator.app draws its own copy of the screen and holds an AX frontend; with it open,
# AXe sometimes refuses input before sending anything. Keep the headless CoreSimulator only.
if pgrep -x Simulator >/dev/null; then
  echo "[diag] closing Simulator.app so the simulator has a single frontend"
  osascript -e 'quit app "Simulator"' 2>/dev/null || killall Simulator 2>/dev/null || true
  sleep 3
fi
run "doctor" axe doctor --udid "$UDID" --output json
run "describe-ui" axe describe-ui --udid "$UDID" --output json
python3 scripts/ios/screen.py "${RUNNER_TEMP:-/tmp}/diag" 90 2>&1 | head -3
echo "[diag] done"
exit 0

#!/usr/bin/env bash
# Gestures on the iOS simulator, positions in POINTS (as read on screen.py images).
#   gesture.sh tap X Y | long-press X Y | swipe X1 Y1 X2 Y2 | scroll down|up
#   gesture.sh back (left-edge swipe) | dismiss-sheet | enter | home | open | relaunch | url URL
#
# AXe refuses some taps before sending anything (error code rejectedBeforeInput, an AX/input
# session that did not come up). A refusal delivers no input, so the same point can be tried
# again on another route. Failures are written to results/<persona>/gesture.log so a run can be
# read afterwards.
set -euo pipefail
: "${UDID:?UDID missing}" "${APP_ID:?APP_ID missing}"
LOG=${GESTURE_LOG:-results/${PERSONA:-unknown}/gesture.log}
mkdir -p "$(dirname "$LOG")" 2>/dev/null || true
size() {
  W=$(cat "${RUNNER_TEMP:-/tmp}/width_points" 2>/dev/null || echo 390)
  H=$(python3 -c "import glob,os;from PIL import Image
f=sorted(glob.glob('results/**/*.png',recursive=True),key=os.path.getmtime)
print(Image.open(f[-1]).size[1] if f else 844)" 2>/dev/null || echo 844)
}
log() { printf '%s %s\n' "$(date -u +%H:%M:%S)" "$*" >> "$LOG" 2>/dev/null || true; }
# One attempt per route. Prints the receipt to the log only when it fails.
attempt() { # route, args...
  local route=$1; shift
  local out
  if out=$("$@" 2>&1); then return 0; fi
  log "[$route] $* -> ${out//$'\n'/ }"
  return 1
}
tap_point() {
  local x=$1 y=$2
  # A read first: AXe needs a live accessibility session, and reading the tree wakes it.
  axe describe-ui --udid "$UDID" --output json >/dev/null 2>&1 || true
  # 1 physical, 2 simulator, 3 touch, 4 fresh input service + physical, 5 batch, 6 physical again
  attempt physical      axe tap -x "$x" -y "$y" --tap-style physical --udid "$UDID" && return 0
  sleep 1
  attempt simulator     axe tap -x "$x" -y "$y" --tap-style simulator --udid "$UDID" && return 0
  sleep 1
  attempt touch         axe touch -x "$x" -y "$y" --down --up --delay 0.1 --udid "$UDID" && return 0
  # A stalled input service is restarted by ending the helper; the next call starts a fresh one.
  log "restarting the AXe input service"
  pkill -x axe 2>/dev/null || true
  sleep 3
  attempt physical2     axe tap -x "$x" -y "$y" --tap-style physical --udid "$UDID" && return 0
  sleep 2
  attempt batch         axe batch --step "tap -x $x -y $y" --udid "$UDID" && return 0
  sleep 2
  attempt physical3     axe tap -x "$x" -y "$y" --tap-style physical --udid "$UDID" && return 0
  echo "gesture: every tap route at ($x,$y) was refused (no input was sent)" >&2
  log "GAVE UP tap $x $y"
  return 1
}
case "${1:-}" in
  tap) tap_point "$2" "$3" ;;
  long-press) axe touch -x "$2" -y "$3" --down --up --delay 1 --udid "$UDID" ;;
  swipe) axe swipe --start-x "$2" --start-y "$3" --end-x "$4" --end-y "$5" --duration 0.5 --udid "$UDID" ;;
  scroll) size; x=$((W / 2))
    if [ "${2:-down}" = down ]; then
      axe swipe --start-x $x --start-y $((H * 3 / 4)) --end-x $x --end-y $((H / 4)) --duration 0.5 --udid "$UDID" \
        || { sleep 2; pkill -x axe 2>/dev/null || true; sleep 2; axe swipe --start-x $x --start-y $((H * 3 / 4)) --end-x $x --end-y $((H / 4)) --duration 0.5 --udid "$UDID"; }
    else
      axe swipe --start-x $x --start-y $((H / 4)) --end-x $x --end-y $((H * 3 / 4)) --duration 0.5 --udid "$UDID" \
        || { sleep 2; pkill -x axe 2>/dev/null || true; sleep 2; axe swipe --start-x $x --start-y $((H / 4)) --end-x $x --end-y $((H * 3 / 4)) --duration 0.5 --udid "$UDID"; }
    fi ;;
  back) size; axe gesture swipe-from-left-edge --screen-width "$W" --screen-height "$H" --udid "$UDID" ;;
  dismiss-sheet) size; axe swipe --start-x $((W / 2)) --start-y $((H / 6)) --end-x $((W / 2)) --end-y $((H * 5 / 6)) --duration 0.6 --udid "$UDID" ;;
  enter) axe key 40 --udid "$UDID" ;;
  home) axe button home --udid "$UDID" ;;
  open) xcrun simctl launch "$UDID" "$APP_ID" >/dev/null ;;
  relaunch) xcrun simctl terminate "$UDID" "$APP_ID" >/dev/null 2>&1 || true; sleep 1; xcrun simctl launch "$UDID" "$APP_ID" >/dev/null; sleep 5 ;;
  url) xcrun simctl openurl "$UDID" "$2" ;;
  *) echo "unknown gesture: ${1:-}"; exit 2 ;;
esac
sleep 1
echo "done: $*"

#!/usr/bin/env bash
# 05-orca-clamshell-test-check.sh
# Read-only verification snapshot to confirm display-off vs system-awake behavior.

set -euo pipefail

CONF_FILE="/Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell.conf"
TIMED_HOURS=8
LID_RESET_DEBOUNCE_SECONDS=5
OFF_SLEEP_WAIT_SECONDS=3
UNPLUG_DISARM_MINUTES=30
LOG_RETENTION_DAYS=14
LOG_MAX_LINES=500
if [[ -f "$CONF_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$CONF_FILE"
fi

echo "=== $(date '+%Y-%m-%d %H:%M:%S') ==="
echo ""
echo "--- Configured Mode & Defaults (clamshell.conf) ---"
active_mode="OFF"
if [[ -f /tmp/orca-clamshell-armed ]]; then
  if [[ -f /tmp/orca-clamshell-mode ]]; then
    active_mode=$(cat /tmp/orca-clamshell-mode 2>/dev/null || echo "timed")
  else
    active_mode="timed"
  fi
fi
if [[ "$active_mode" == "timed" ]] && [[ -f /tmp/orca-clamshell-hours ]]; then
  active_hours=$(cat /tmp/orca-clamshell-hours 2>/dev/null || echo "$TIMED_HOURS")
  echo "Mode: timed (${active_hours}h, resets after lid open ${LID_RESET_DEBOUNCE_SECONDS}s)"
elif [[ "$active_mode" == "timed" ]]; then
  echo "Mode: timed (active session started before mode-file update)"
elif [[ "$active_mode" == "yolo" ]]; then
  echo "Mode: yolo (NO TIMER — keep on open ventilated desk)"
else
  echo "Mode: OFF (plain Mac defaults)"
fi
echo "Defaults: timed=${TIMED_HOURS}h | lid_reset_debounce=${LID_RESET_DEBOUNCE_SECONDS}s | off_sleep_wait=${OFF_SLEEP_WAIT_SECONDS}s | unplug_disarm=${UNPLUG_DISARM_MINUTES}m"

echo ""
echo "--- Amphetamine AppleScript State ---"
osascript -e 'tell application "Amphetamine" to return "active=" & (session is active) & ", closedDisplay=" & (closed display mode enabled) & ", displaySleepAllowed=" & (display sleep allowed) & ", secondsLeft=" & (session time remaining)'

echo ""
echo "--- Lid & Clamshell Kernel State ---"
ioreg -r -k AppleClamshellState -d 4 2>/dev/null | grep -E '"AppleClamshellState"|"AppleClamshellCausesSleep"|"SleepDisabled"' | sed 's/^[[:space:]|]*//' || echo "(unavailable)"

echo ""
echo "--- Clamshell Helpers (should be stopped when OFF) ---"
watcher_pid=""
if [[ -f /tmp/orca-clamshell-watcher.pid ]]; then
  watcher_pid=$(cat /tmp/orca-clamshell-watcher.pid 2>/dev/null || true)
fi
if [[ -n "$watcher_pid" ]] && kill -0 "$watcher_pid" 2>/dev/null; then
  echo "Watcher: running (pid ${watcher_pid})"
else
  echo "Watcher: stopped"
fi
[[ -f /tmp/orca-clamshell-armed ]] && echo "Armed flag: present" || echo "Armed flag: absent"

cu_pid=""
if [[ -f /tmp/orca-cu-caffeinate.pid ]]; then
  cu_pid=$(cat /tmp/orca-cu-caffeinate.pid 2>/dev/null || true)
fi
if [[ -f /tmp/orca-cu-active ]] || { [[ -n "$cu_pid" ]] && kill -0 "$cu_pid" 2>/dev/null; }; then
  echo "Computer Use hold: active (pid ${cu_pid:-unknown})"
else
  echo "Computer Use hold: inactive"
fi

echo ""
echo "--- Key Sleep Assertions (1 = active) ---"
pmset -g assertions | grep -E "PreventUserIdleDisplaySleep|PreventUserIdleSystemSleep|PreventSystemSleep" | head -n 3 || true

echo ""
echo "--- Idle Sleep Blockers (grouped by process) ---"
blockers=$(pmset -g assertions | awk '
  /PreventUserIdleSystemSleep named:/ {
    match($0, /\([^)]+\)/)
    proc = substr($0, RSTART + 1, RLENGTH - 2)
    count[proc]++
    if (match($0, /\] [0-9]+:[0-9]+:[0-9]+/)) {
      dur = substr($0, RSTART + 2, RLENGTH - 2)
      split(dur, t, ":")
      hrs = t[1] + 0
      secs = hrs * 3600 + (t[2] + 0) * 60 + (t[3] + 0)
      if (hrs > maxhrs[proc]) maxhrs[proc] = hrs
      if (!(proc in oldest_secs) || secs > oldest_secs[proc]) {
        oldest_secs[proc] = secs
        oldest[proc] = dur
      }
    }
  }
  END {
    for (p in count) {
      note = ""
      if (maxhrs[p] >= 1 || count[p] >= 5) note = "  [CHECK: long-lived/many]"
      printf "%s: %d (oldest %s)%s\n", p, count[p], (oldest[p] ? oldest[p] : "?"), note
    }
  }
' | sort || true)
if [[ -n "$blockers" ]]; then
  echo "$blockers"
else
  echo "(none)"
fi
echo ""
echo "--- Amphetamine Assertions ---"
pmset -g assertions | grep -i "Amphetamine" || echo "(none)"

echo ""
echo "--- Power & SleepDisabled ---"
pmset -g batt
pmset -g | grep -E "SleepDisabled|^\s*sleep\s" || true

echo ""
echo "--- Clamshell History Log (last 10 | GC: ${LOG_RETENTION_DAYS}d / max ${LOG_MAX_LINES} lines) ---"
/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh show 10 || echo "(unavailable)"

echo ""
echo "--- Last 8 Sleep / Wake / Clamshell Events ---"
pmset -g log | grep -E "Entering Sleep|Wake from|Clamshell" | tail -n 8 || echo "(no recent events)"

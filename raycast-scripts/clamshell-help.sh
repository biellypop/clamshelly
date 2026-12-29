#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Clamshell Help
# @raycast.mode fullOutput

# Optional parameters:
# @raycast.icon ❓
# @raycast.packageName Orca Clamshell
# @raycast.description Cheat-sheet for all Clamshell aliases (co, cd, ct, cy, cf, cs, ch) and current defaults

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

cat <<EOF
=== Orca Clamshell Shortcuts ===

  co [hours]   Clamshell ON (AC-only, timed; default ${TIMED_HOURS}h)
               - Screen turns off automatically when you close the lid.
               - Opening the lid for ${LID_RESET_DEBOUNCE_SECONDS}s+ safely restarts the timer.
               - Optional override: pass hours (e.g. "co 4").

  cd           Clamshell ON + Display OFF immediately (even lid open).
               - Same timed AC-only behavior as co.

  ct           Toggle Clamshell ON/OFF.
               - Stops either co or cy; starts timed co (${TIMED_HOURS}h default).

  cy           Clamshell YOLO — Mac mini / Desk Mode (NO TIMER, AC-only).
               - Stays awake indefinitely on AC until cf or unplug.
               - CAUTION: Open, ventilated desk ONLY (never in a bag).

  cf           Clamshell OFF (even while plugged in).
               - Stops all helpers & Computer Use wake holds.
               - Waits ${OFF_SLEEP_WAIT_SECONDS}s for Power Protect, sleeps right away if lid closed.

  cs           Clamshell Status (mode, time left, lid state, blockers).

  ch           This help sheet.

=== Current Config (clamshell.conf) ===
  File: ${CONF_FILE}
  TIMED_HOURS=${TIMED_HOURS}                 (default co/cd/ct hours)
  LID_RESET_DEBOUNCE_SECONDS=${LID_RESET_DEBOUNCE_SECONDS}   (lid must stay open before reset)
  OFF_SLEEP_WAIT_SECONDS=${OFF_SLEEP_WAIT_SECONDS}       (wait for Power Protect before sleep)
  UNPLUG_DISARM_MINUTES=${UNPLUG_DISARM_MINUTES}       (auto-disarm if left on battery)
  LOG_RETENTION_DAYS=${LOG_RETENTION_DAYS}          (auto-GC drops older log entries)
  LOG_MAX_LINES=${LOG_MAX_LINES}              (auto-GC caps history log length)

=== History Log (AM/PM) ===
  ~/orca/projects/Home/clamshell-shortcuts/logs/history.log
  Auto-GC runs on every logged event. Manual GC: clamshell-log.sh gc

=== Safety Nets (co and cy) ===
  - AC-only: blocked from starting while unplugged.
  - Unplug: pauses immediately & sleeps if lid is closed.
  - Quick replug (< ${UNPLUG_DISARM_MINUTES}m): resumes your mode automatically.
  - Long unplug (>= ${UNPLUG_DISARM_MINUTES}m): disarms completely to plain Mac defaults.
  - Reminder: keep Amphetamine -> Sessions -> End Session On Low Battery at 20%.
EOF

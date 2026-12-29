#!/bin/bash
# Shared cleanup and closed-lid sleep safeguard for Orca Clamshell Mode.
#
# Called when Clamshell turns OFF (cf, ct OFF, timer expiry, manual Amphetamine
# stop, unplug pause, or unplug auto-disarm). Cleans up any lingering Computer
# Use wake hold, waits for Amphetamine Power Protect to finish restoring
# SleepDisabled=0, and triggers immediate sleep if the lid is closed with no
# external display attached.
#
# Usage:
#   clamshell-cleanup-sleep.sh            # normal mode (clean up + sleep if lid closed)
#   clamshell-cleanup-sleep.sh --dry-run  # inspect & report decision without changing state

set -u

SCRIPT_DIR="/Users/biennelle/orca/projects/Home/clamshell-shortcuts"
CONF_FILE="${SCRIPT_DIR}/clamshell.conf"
LOGGER="${SCRIPT_DIR}/clamshell-log.sh"
OFF_SLEEP_WAIT_SECONDS=3
if [[ -f "$CONF_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$CONF_FILE"
fi
if ! [[ "${OFF_SLEEP_WAIT_SECONDS:-}" =~ ^[0-9]+$ ]]; then
  OFF_SLEEP_WAIT_SECONDS=3
fi

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=true
fi

CU_ACTIVE_FILE="/tmp/orca-cu-active"
CU_PID_FILE="/tmp/orca-cu-caffeinate.pid"
CU_PREV_FILE="/tmp/orca-cu-prev-state"

get_lid_state() {
  ioreg -r -k AppleClamshellState -d 4 2>/dev/null | grep -m1 '"AppleClamshellState"' | awk -F'= ' '{print $2}' | tr -d '[:space:]'
}

get_sleep_disabled() {
  pmset -g 2>/dev/null | awk '/SleepDisabled/{print $2; exit}'
}

has_external_display() {
  local ext
  ext=$(system_profiler SPDisplaysDataType 2>/dev/null | awk '
    /^        [^ ].*:$/ {
      if (in_display && online && !is_internal) found = 1
      in_display = 1; online = 0; is_internal = 0
      next
    }
    in_display && /Display Type:.*Built-in/ { is_internal = 1 }
    in_display && /Connection Type:.*Internal/ { is_internal = 1 }
    in_display && /Online: Yes/ { online = 1 }
    END {
      if (in_display && online && !is_internal) found = 1
      print (found ? "yes" : "no")
    }
  ')
  [[ "$ext" == "yes" ]]
}

cleanup_computer_use_hold() {
  if [[ "$DRY_RUN" == "true" ]]; then
    return 0
  fi
  if [[ -f "$CU_PID_FILE" ]]; then
    local old_pid
    old_pid=$(cat "$CU_PID_FILE" 2>/dev/null)
    if [[ -n "$old_pid" ]] && kill -0 "$old_pid" 2>/dev/null; then
      kill "$old_pid" 2>/dev/null || true
    fi
    rm -f "$CU_PID_FILE"
  fi
  rm -f "$CU_ACTIVE_FILE" "$CU_PREV_FILE"
}

notify_warning() {
  local msg="$1"
  osascript -e "display notification \"${msg}\" with title \"Orca Clamshell WARNING\" sound name \"Basso\"" >/dev/null 2>&1 || true
}

cleanup_computer_use_hold

# Give Amphetamine Power Protect breathing room to flip SleepDisabled back to 0.
# (Fixes the race where PMRD checks Clamshell Sleep before Power Protect finishes.)
sleep_disabled="$(get_sleep_disabled)"
if [[ "$DRY_RUN" == "false" ]]; then
  sleep "$OFF_SLEEP_WAIT_SECONDS"
  sleep_disabled="$(get_sleep_disabled)"
  attempts=0
  while [[ "$sleep_disabled" == "1" ]] && (( attempts < 3 )); do
    sleep 1
    sleep_disabled="$(get_sleep_disabled)"
    attempts=$((attempts + 1))
  done
fi

lid="$(get_lid_state)"
ext_display="no"
if has_external_display; then
  ext_display="yes"
fi

if [[ "$DRY_RUN" == "true" ]]; then
  echo "DRY_RUN: lid=${lid:-unknown} sleep_disabled=${sleep_disabled:-unknown} external_display=${ext_display} wait=${OFF_SLEEP_WAIT_SECONDS}s"
  if [[ "$sleep_disabled" == "1" ]]; then
    echo "DECISION: WARN_SLEEP_DISABLED"
  elif [[ "$lid" == "Yes" ]] && [[ "$ext_display" == "no" ]]; then
    echo "DECISION: WOULD_SLEEP_NOW"
  else
    echo "DECISION: OK_NORMAL"
  fi
  exit 0
fi

if [[ "$sleep_disabled" == "1" ]]; then
  notify_warning "SleepDisabled is still 1 after stopping Amphetamine. Normal sleep may be blocked."
  /bin/bash "$LOGGER" log WARN_SLEEP_DISABLED "lid=${lid:-unknown} ext_display=${ext_display}" >/dev/null 2>&1 || true
  echo "WARN_SLEEP_DISABLED"
  exit 2
fi

if [[ "$lid" == "Yes" ]] && [[ "$ext_display" == "no" ]]; then
  /bin/bash "$LOGGER" log SLEEP_NOW "lid=Closed sleep_disabled=0 ext_display=no" >/dev/null 2>&1 || true
  /usr/bin/pmset sleepnow >/dev/null 2>&1 || true
  echo "SLEEPING"
  exit 0
fi

/bin/bash "$LOGGER" log CLEANUP_OK "lid=${lid:-unknown} sleep_disabled=${sleep_disabled:-unknown} ext_display=${ext_display}" >/dev/null 2>&1 || true
echo "OK_NORMAL"
exit 0

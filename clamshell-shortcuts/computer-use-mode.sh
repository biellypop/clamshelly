#!/bin/bash
# Temporary display-keep-awake helper for Computer Use during Clamshell Mode.
#
# Usage:
#   computer-use-mode.sh start [max_seconds]   # keep display awake (default 600s / 10m max)
#   computer-use-mode.sh stop                  # release wake lock & restore lid display state
#   computer-use-mode.sh status                # report current lock, lid, and CU state
#
# Security: Never attempts to unlock or bypass the macOS lock screen.
# If the screen is already locked, "start" exits non-zero and prints LOCKED.

ACTIVE_FILE="/tmp/orca-cu-active"
PID_FILE="/tmp/orca-cu-caffeinate.pid"
PREV_FILE="/tmp/orca-cu-prev-state"
ARMED_FILE="/tmp/orca-clamshell-armed"

is_screen_locked() {
  ioreg -n Root -d1 -a 2>/dev/null | grep -A1 "CGSSessionScreenIsLocked" | grep -q "<true/>"
}

get_lid_state() {
  ioreg -r -k AppleClamshellState -d 4 2>/dev/null | grep -m1 '"AppleClamshellState"' | awk -F'= ' '{print $2}' | tr -d '[:space:]'
}

cleanup_caffeinate() {
  if [[ -f "$PID_FILE" ]]; then
    local old_pid
    old_pid=$(cat "$PID_FILE" 2>/dev/null)
    if [[ -n "$old_pid" ]] && kill -0 "$old_pid" 2>/dev/null; then
      kill "$old_pid" 2>/dev/null
    fi
    rm -f "$PID_FILE"
  fi
}

case "${1:-status}" in
  start)
    max_secs="${2:-600}"
    lid=$(get_lid_state)
    clamshell_armed="false"
    [[ -f "$ARMED_FILE" ]] && clamshell_armed="true"

    if is_screen_locked; then
      # Briefly wake the display so remote desktop apps (e.g. RustDesk) show the lock screen immediately
      /usr/bin/caffeinate -u -t 10 >/dev/null 2>&1 &
      echo "LOCKED: macOS screen is locked. Woke the display briefly (10s) so you can unlock via RustDesk / remote device, then retry."
      exit 2
    fi

    # Save previous state once (don't overwrite if start is called twice)
    if [[ ! -f "$PREV_FILE" ]]; then
      {
        echo "prev_lid=${lid}"
        echo "prev_armed=${clamshell_armed}"
      } > "$PREV_FILE"
    fi

    cleanup_caffeinate
    echo "active" > "$ACTIVE_FILE"

    # Hold display awake + user activity assertion, capped at max_secs
    /usr/bin/caffeinate -d -i -u -t "$max_secs" >/dev/null 2>&1 &
    echo "$!" > "$PID_FILE"

    echo "OK: Computer Use mode ON (max ${max_secs}s | lid=${lid} | clamshell_armed=${clamshell_armed})"
    ;;

  stop)
    cleanup_caffeinate
    rm -f "$ACTIVE_FILE"

    prev_lid="No"
    if [[ -f "$PREV_FILE" ]]; then
      # shellcheck disable=SC1090
      source "$PREV_FILE"
      rm -f "$PREV_FILE"
    fi

    cur_lid=$(get_lid_state)
    if [[ -f "$ARMED_FILE" ]] && [[ "$cur_lid" == "Yes" || "$prev_lid" == "Yes" ]]; then
      echo "OK: Computer Use mode OFF — Clamshell still armed & lid closed, turning display OFF."
      /usr/bin/pmset displaysleepnow
    else
      echo "OK: Computer Use mode OFF — restored normal state (lid=${cur_lid})."
    fi
    ;;

  status)
    locked="false"
    is_screen_locked && locked="true"
    lid=$(get_lid_state)
    cu="false"
    [[ -f "$ACTIVE_FILE" ]] && cu="true"
    armed="false"
    [[ -f "$ARMED_FILE" ]] && armed="true"
    echo "cu_active=${cu} screen_locked=${locked} lid=${lid} clamshell_armed=${armed}"
    ;;

  *)
    echo "Usage: $0 {start [max_seconds]|stop|status}"
    exit 1
    ;;
esac

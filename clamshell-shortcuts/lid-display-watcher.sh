#!/bin/bash
# Stateful lid + AC-power watcher for Orca Clamshell Mode.
#
# Supports two AC-only modes (stored in /tmp/orca-clamshell-mode):
#   * timed (co / cd / ct): fixed hours cap (default from clamshell.conf),
#                           resets safely after lid stays open LID_RESET_DEBOUNCE_SECONDS.
#   * yolo  (cy):           infinite Mac mini / desk mode (no timer).
#
# Unplug safety net (both modes):
#   * Unplugged (Battery): PAUSES Clamshell Mode immediately, runs cleanup + sleep safeguard.
#   * Plugged back in within UNPLUG_DISARM_MINUTES: resumes the active mode automatically.
#   * Left unplugged past UNPLUG_DISARM_MINUTES: disarms completely (plain Mac defaults).
#   * Explicit cf / ct OFF: stops the watcher ("stop") and removes all state files.

SCRIPT_DIR="/Users/biennelle/orca/projects/Home/clamshell-shortcuts"
CONF_FILE="${SCRIPT_DIR}/clamshell.conf"
CLEANUP_HELPER="${SCRIPT_DIR}/clamshell-cleanup-sleep.sh"
LOGGER="${SCRIPT_DIR}/clamshell-log.sh"

PIDFILE="/tmp/orca-clamshell-watcher.pid"
ARMEDFILE="/tmp/orca-clamshell-armed"
MODEFILE="/tmp/orca-clamshell-mode"
HOURSFILE="/tmp/orca-clamshell-hours"

# Defaults (overridden by clamshell.conf)
TIMED_HOURS=8
LID_RESET_DEBOUNCE_SECONDS=5
OFF_SLEEP_WAIT_SECONDS=3
UNPLUG_DISARM_MINUTES=30
if [[ -f "$CONF_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$CONF_FILE"
fi
[[ "${TIMED_HOURS:-}" =~ ^[1-9][0-9]*$ ]] || TIMED_HOURS=8
[[ "${LID_RESET_DEBOUNCE_SECONDS:-}" =~ ^[1-9][0-9]*$ ]] || LID_RESET_DEBOUNCE_SECONDS=5
[[ "${UNPLUG_DISARM_MINUTES:-}" =~ ^[1-9][0-9]*$ ]] || UNPLUG_DISARM_MINUTES=30

clear_state_files() {
  rm -f "$ARMEDFILE" "$MODEFILE" "$HOURSFILE"
}

# Handle "stop" argument cleanly (explicit cf / ct OFF)
if [[ "${1:-}" == "stop" ]]; then
  clear_state_files
  if [[ -f "$PIDFILE" ]]; then
    old_pid=$(cat "$PIDFILE" 2>/dev/null)
    if [[ -n "$old_pid" ]] && kill -0 "$old_pid" 2>/dev/null; then
      kill "$old_pid" 2>/dev/null || true
    fi
    rm -f "$PIDFILE"
  fi
  exit 0
fi

# Stop any previous watcher instance so only one runs at a time
if [[ -f "$PIDFILE" ]]; then
  old_pid=$(cat "$PIDFILE" 2>/dev/null)
  if [[ -n "$old_pid" ]] && [[ "$old_pid" != "$$" ]] && kill -0 "$old_pid" 2>/dev/null; then
    kill "$old_pid" 2>/dev/null || true
  fi
fi

echo "$$" > "$PIDFILE"
echo "armed" > "$ARMEDFILE"
[[ -f "$MODEFILE" ]] || echo "timed" > "$MODEFILE"
[[ -f "$HOURSFILE" ]] || echo "$TIMED_HOURS" > "$HOURSFILE"
trap '[[ "$(cat "$PIDFILE" 2>/dev/null)" == "$$" ]] && rm -f "$PIDFILE"' EXIT

get_mode() {
  local m="timed"
  if [[ -f "$MODEFILE" ]]; then
    m=$(cat "$MODEFILE" 2>/dev/null | tr -d '[:space:]')
  fi
  [[ "$m" == "yolo" ]] && echo "yolo" || echo "timed"
}

get_hours() {
  local h="$TIMED_HOURS"
  if [[ -f "$HOURSFILE" ]]; then
    h=$(cat "$HOURSFILE" 2>/dev/null | tr -d '[:space:]')
  fi
  [[ "$h" =~ ^[1-9][0-9]*$ ]] && echo "$h" || echo "$TIMED_HOURS"
}

is_clamshell_active() {
  local state
  state=$(osascript -e 'tell application "Amphetamine"
    if running then
      return ((session is active) and (closed display mode enabled))
    else
      return false
    end if
  end tell' 2>/dev/null)
  [[ "$state" == "true" ]]
}

disable_clamshell() {
  osascript -e 'tell application "Amphetamine"
    if running then
      disable closed display mode
      end session
    end if
  end tell' >/dev/null 2>&1
}

enable_clamshell() {
  local mode hours
  mode=$(get_mode)
  hours=$(get_hours)

  # End any existing session and wait 2s so Amphetamine Power Protect's
  # disable script finishes before enable runs (prevents SleepDisabled staying 0).
  if is_clamshell_active; then
    disable_clamshell
    sleep 2
  fi

  if [[ "$mode" == "yolo" ]]; then
    osascript -e 'tell application "Amphetamine"
      if not running then launch
      start new session with options {duration:0, interval:0, displaySleepAllowed:true}
      enable closed display mode
    end tell' >/dev/null 2>&1
  else
    osascript -e "tell application \"Amphetamine\"
      if not running then launch
      start new session with options {duration:${hours}, interval:hours, displaySleepAllowed:true}
      enable closed display mode
    end tell" >/dev/null 2>&1
  fi
}

is_on_ac() {
  pmset -g batt 2>/dev/null | grep -q "'AC Power'"
}

get_lid_state() {
  ioreg -r -k AppleClamshellState -d 4 2>/dev/null | grep -m1 '"AppleClamshellState"' | awk -F'= ' '{print $2}' | tr -d '[:space:]'
}

notify() {
  local title="$1"
  local msg="$2"
  osascript -e "display notification \"$msg\" with title \"$title\"" >/dev/null 2>&1 || true
}

log_event() {
  /bin/bash "$LOGGER" log "$@" >/dev/null 2>&1 || true
}

prev_lid=$(get_lid_state)
paused_since=0
if is_on_ac; then
  prev_ac="true"
  paused="false"
else
  prev_ac="false"
  paused="true"
  paused_since=$(date +%s)
fi
tick=0
unplug_disarm_secs=$((UNPLUG_DISARM_MINUTES * 60))

while true; do
  sleep 2
  tick=$((tick + 1))

  # Respect explicit disarm (cf / ct OFF)
  if [[ ! -f "$ARMEDFILE" ]]; then
    exit 0
  fi

  if is_on_ac; then
    cur_ac="true"
  else
    cur_ac="false"
  fi

  # AC -> Battery transition: pause Clamshell Mode immediately so Mac sleeps safely
  if [[ "$prev_ac" == "true" ]] && [[ "$cur_ac" == "false" ]]; then
    sleep 2
    if ! is_on_ac && [[ -f "$ARMEDFILE" ]]; then
      disable_clamshell
      paused="true"
      paused_since=$(date +%s)
      prev_ac="false"
      notify "Orca Clamshell PAUSED" "Unplugged — normal sleep active (auto-disarms in ${UNPLUG_DISARM_MINUTES}m). Plug back in to resume, or run cf."
      log_event UNPLUG_PAUSE "mode=$(get_mode) lid=$(get_lid_state) auto_disarm=${UNPLUG_DISARM_MINUTES}m"
      /bin/bash "$CLEANUP_HELPER" >/dev/null 2>&1 || true
      continue
    fi
  fi

  # Battery -> AC transition: automatically resume the active mode (timed or yolo)
  if [[ "$prev_ac" == "false" ]] && [[ "$cur_ac" == "true" ]] && [[ "$paused" == "true" ]]; then
    sleep 1
    if is_on_ac && [[ -f "$ARMEDFILE" ]]; then
      enable_clamshell
      paused="false"
      paused_since=0
      prev_ac="true"
      mode=$(get_mode)
      if [[ "$mode" == "yolo" ]]; then
        notify "Orca Clamshell YOLO" "AC reconnected — no-timer desk mode resumed. Keep laptop ventilated."
        log_event AC_RESUME "mode=yolo lid=$(get_lid_state)"
      else
        hours=$(get_hours)
        notify "Orca Clamshell ON" "AC reconnected — Clamshell resumed (${hours}h cap, resets on lid open)."
        log_event AC_RESUME "mode=timed hours=${hours} lid=$(get_lid_state)"
      fi
      prev_lid=$(get_lid_state)
      continue
    fi
  fi

  prev_ac="$cur_ac"

  # While paused on battery, auto-disarm completely after UNPLUG_DISARM_MINUTES
  if [[ "$paused" == "true" ]]; then
    now=$(date +%s)
    if (( paused_since > 0 )) && (( now - paused_since >= unplug_disarm_secs )); then
      clear_state_files
      notify "Orca Clamshell OFF" "Unplugged for over ${UNPLUG_DISARM_MINUTES}m — disarmed back to normal Mac defaults."
      log_event UNPLUG_DISARM "unplugged>=${UNPLUG_DISARM_MINUTES}m lid=$(get_lid_state)"
      /bin/bash "$CLEANUP_HELPER" >/dev/null 2>&1 || true
      exit 0
    fi
    prev_lid=$(get_lid_state)
    continue
  fi

  # Only check lid, timer reset, & Amphetamine auto-expiry while actively on AC
  # Every ~10s, confirm Amphetamine is still active (if timer expired or stopped manually, disarm & sleep if lid closed)
  if (( tick % 5 == 0 )); then
    if ! is_clamshell_active; then
      clear_state_files
      log_event EXPIRY_OFF "lid=$(get_lid_state) reason=amphetamine_inactive"
      /bin/bash "$CLEANUP_HELPER" >/dev/null 2>&1 || true
      exit 0
    fi
  fi

  lid=$(get_lid_state)

  # Open -> Closed: turn display OFF unless Computer Use hold is active
  if [[ ! -f /tmp/orca-cu-active ]] && [[ "$prev_lid" == "No" ]] && [[ "$lid" == "Yes" ]]; then
    sleep 1
    if [[ ! -f /tmp/orca-cu-active ]] && [[ "$(get_lid_state)" == "Yes" ]] && is_on_ac && [[ -f "$ARMEDFILE" ]] && is_clamshell_active; then
      log_event LID_CLOSE_DISP_OFF "mode=$(get_mode)"
      /usr/bin/pmset displaysleepnow
    fi
  fi

  # Closed -> Open (timed mode only): safely reset session timer after debounce while lid stays open
  if [[ "$(get_mode)" == "timed" ]] && [[ "$prev_lid" == "Yes" ]] && [[ "$lid" == "No" ]]; then
    sleep "$LID_RESET_DEBOUNCE_SECONDS"
    if [[ "$(get_lid_state)" == "No" ]] && is_on_ac && [[ -f "$ARMEDFILE" ]] && [[ "$(get_mode)" == "timed" ]] && is_clamshell_active; then
      enable_clamshell
      hours=$(get_hours)
      notify "Orca Clamshell Reset" "Lid opened — timer restarted for a fresh ${hours}h."
      log_event LID_OPEN_RESET "mode=timed hours=${hours} debounce=${LID_RESET_DEBOUNCE_SECONDS}s"
    fi
  fi

  prev_lid="$lid"
done

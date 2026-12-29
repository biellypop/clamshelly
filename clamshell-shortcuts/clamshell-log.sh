#!/bin/bash
# Lightweight AM/PM history logger with automatic garbage collection for Orca Clamshell Mode.
#
# Usage:
#   clamshell-log.sh log <EVENT> [details...]   # append entry + auto-GC
#   clamshell-log.sh show [N]                   # show last N entries (default 10)
#   clamshell-log.sh gc                         # run GC now & report before/after
#   clamshell-log.sh path                       # print log path

set -u

SCRIPT_DIR="/Users/biennelle/orca/projects/Home/clamshell-shortcuts"
CONF_FILE="${SCRIPT_DIR}/clamshell.conf"
LOG_DIR="${SCRIPT_DIR}/logs"
LOG_FILE="${LOG_DIR}/history.log"

LOG_RETENTION_DAYS=14
LOG_MAX_LINES=500
if [[ -f "$CONF_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$CONF_FILE"
fi
[[ "${LOG_RETENTION_DAYS:-}" =~ ^[1-9][0-9]*$ ]] || LOG_RETENTION_DAYS=14
[[ "${LOG_MAX_LINES:-}" =~ ^[1-9][0-9]*$ ]] || LOG_MAX_LINES=500

mkdir -p "$LOG_DIR"

run_gc() {
  [[ -f "$LOG_FILE" ]] || return 0
  local cutoff tmp
  cutoff=$(date -v-"${LOG_RETENTION_DAYS}"d '+%Y-%m-%d' 2>/dev/null || echo "")
  tmp="${LOG_FILE}.tmp.$$"
  if [[ -n "$cutoff" ]]; then
    awk -F' \\| ' -v cutoff="$cutoff" 'substr($1, 1, 10) >= cutoff' "$LOG_FILE" | tail -n "$LOG_MAX_LINES" > "$tmp"
  else
    tail -n "$LOG_MAX_LINES" "$LOG_FILE" > "$tmp"
  fi
  mv "$tmp" "$LOG_FILE"
}

cmd="${1:-show}"
case "$cmd" in
  log)
    shift
    event="${1:-INFO}"
    shift || true
    details="${*:-}"
    ts=$(date '+%Y-%m-%d %I:%M:%S %p')
    if [[ -n "$details" ]]; then
      printf '%s | %s | %s\n' "$ts" "$event" "$details" >> "$LOG_FILE"
    else
      printf '%s | %s\n' "$ts" "$event" >> "$LOG_FILE"
    fi
    run_gc
    ;;

  show)
    n="${2:-10}"
    [[ "$n" =~ ^[1-9][0-9]*$ ]] || n=10
    if [[ -f "$LOG_FILE" ]] && [[ -s "$LOG_FILE" ]]; then
      tail -n "$n" "$LOG_FILE"
    else
      echo "(no entries yet)"
    fi
    ;;

  gc)
    before=0
    [[ -f "$LOG_FILE" ]] && before=$(wc -l < "$LOG_FILE" | tr -d '[:space:]')
    run_gc
    after=0
    [[ -f "$LOG_FILE" ]] && after=$(wc -l < "$LOG_FILE" | tr -d '[:space:]')
    echo "GC done: ${before} -> ${after} lines (keep ${LOG_RETENTION_DAYS}d, max ${LOG_MAX_LINES} lines)"
    ;;

  path)
    echo "$LOG_FILE"
    ;;

  *)
    echo "Usage: $0 {log <EVENT> [details...]|show [N]|gc|path}"
    exit 1
    ;;
esac

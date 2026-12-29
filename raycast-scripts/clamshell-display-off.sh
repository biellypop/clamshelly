#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Clamshell Display OFF
# @raycast.mode silent

# Optional parameters:
# @raycast.icon 🌑
# @raycast.packageName Orca Clamshell
# @raycast.description Turn display OFF now & ensure AC-only Clamshell (co) is ON (auto-OFF when unplugged)

is_clamshell_on() {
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

if ! is_clamshell_on; then
  osascript /Users/biennelle/orca/projects/Home/clamshell-shortcuts/01-orca-clamshell-on.applescript >/dev/null
  # Abort display-off if Clamshell ON was blocked (e.g. battery <= 25%) or failed
  if ! is_clamshell_on; then
    exit 1
  fi
else
  # Ensure stateful lid watcher is running even if co was enabled earlier without it
  /bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/lid-display-watcher.sh >/dev/null 2>&1 &
fi

# Brief pause so Raycast finishes closing before sleeping the display
sleep 0.5
/usr/bin/pmset displaysleepnow

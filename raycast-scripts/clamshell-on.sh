#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Clamshell ON
# @raycast.mode compact

# Optional parameters:
# @raycast.icon ☕
# @raycast.packageName Orca Clamshell
# @raycast.argument1 { "type": "text", "placeholder": "Hours (optional, default 8)", "optional": true }
# @raycast.description AC-only timed Clamshell ON: auto display-off on lid close, resets on lid open, pauses on unplug

osascript /Users/biennelle/orca/projects/Home/clamshell-shortcuts/01-orca-clamshell-on.applescript "${1:-}"

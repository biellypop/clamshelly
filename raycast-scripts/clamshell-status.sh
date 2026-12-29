#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Clamshell Status
# @raycast.mode fullOutput

# Optional parameters:
# @raycast.icon 📊
# @raycast.packageName Orca Clamshell
# @raycast.description Show Amphetamine, display-sleep, battery, pmset, Tailscale, and Orca status

/Users/biennelle/orca/projects/Home/clamshell-shortcuts/05-orca-clamshell-test-check.sh
echo ""
echo "--- Tailscale & Orca ---"
if [ -x /Applications/Tailscale.app/Contents/MacOS/Tailscale ]; then
  /Applications/Tailscale.app/Contents/MacOS/Tailscale status --self=false >/dev/null 2>&1 && echo "Tailscale: connected" || echo "Tailscale: stopped"
else
  echo "Tailscale: not installed"
fi
pgrep -xq Orca && echo "Orca: running" || echo "Orca: stopped"

echo ""
echo "--- Battery Charge Limiter (batt) ---"
if command -v batt >/dev/null 2>&1; then
  batt status 2>/dev/null | grep -E "Allow charging:|Current charge:|State:|Upper limit:|Lower limit:|Full capacity:" || echo "batt daemon unreachable"
else
  echo "batt: not installed"
fi

-- 06-orca-clamshell-yolo.applescript
-- Clamshell YOLO (Mac mini / Desk Mode) — NO TIMER, AC-only.
--
-- Protections kept:
--   * AC-only: refuses to start while unplugged.
--   * Sets displaySleepAllowed:true and turns display OFF on lid close.
--   * Unplug pauses immediately + sleeps if lid is closed; auto-disarms after
--     UNPLUG_DISARM_MINUTES on battery.
--
-- Caution: No expiry timer on AC. Keep the MacBook Air on an open, ventilated
-- desk (never in a bag or sleeve) and run cf when finished.

on run
	set powerInfo to do shell script "pmset -g batt"
	set onAC to (powerInfo contains "'AC Power'")
	set battPct to my parseBatteryPercent(powerInfo)

	if not onAC then
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh log CY_BLOCKED " & quoted form of ("reason=battery batt=" & battPct & "%") & " >/dev/null 2>&1 || true"
		set msg to "Blocked: Unplugged (Battery " & battPct & "%). Plug in AC power for Clamshell YOLO — Mac stays on normal sleep."
		display notification msg with title "Orca Clamshell BLOCKED" sound name "Basso"
		return msg
	end if

	tell application "Amphetamine"
		if not running then launch
		if (session is active) then
			disable closed display mode
			end session
			delay 2
		end if
		start new session with options {duration:0, interval:0, displaySleepAllowed:true}
		enable closed display mode
		set isActive to session is active
		set cdmOn to closed display mode enabled
	end tell

	if isActive and cdmOn then
		do shell script "printf 'yolo\n' > /tmp/orca-clamshell-mode && rm -f /tmp/orca-clamshell-hours"
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh log CY_ON " & quoted form of ("mode=yolo batt=" & battPct & "%") & " >/dev/null 2>&1 || true"
		set statusMsg to "YOLO ON (NO TIMER) | AC Power (" & battPct & "%) | Open ventilated desk ONLY. Run cf to stop."
		display notification statusMsg with title "Orca Clamshell YOLO" sound name "Ping"
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/lid-display-watcher.sh >/dev/null 2>&1 &"
		return statusMsg
	else
		set errMsg to "Warning: Expected active=true, closedDisplay=true but got active=" & isActive & ", closedDisplay=" & cdmOn & ". Open Amphetamine and confirm the Closed-Display warning dialog."
		display notification errMsg with title "Orca Clamshell CHECK" sound name "Basso"
		return errMsg
	end if
end run

on parseBatteryPercent(battText)
	try
		set numStr to do shell script "echo " & quoted form of battText & " | grep -Eo '[0-9]+%' | head -n 1 | tr -d '%'"
		if numStr is "" then return -1
		return numStr as integer
	on error
		return -1
	end try
end parseBatteryPercent

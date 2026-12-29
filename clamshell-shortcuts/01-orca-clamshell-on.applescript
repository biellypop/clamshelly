-- 01-orca-clamshell-on.applescript
-- Safe timed Clamshell ON for Amphetamine + Orca on MacBook Air M2.
--
-- Protections:
--   * AC-only: refuses to turn ON while unplugged (battery power) so the Mac
--     sleeps normally and never drains the battery.
--   * Default session length comes from clamshell.conf (TIMED_HOURS=8).
--     Pass an optional whole-hours argument (e.g. "co 4") to override for this run.
--   * Sets displaySleepAllowed:true so the built-in screen can turn OFF to save
--     power and reduce heat while the Mac stays awake.
--   * Starts stateful lid watcher: turns display OFF on lid close, safely resets
--     the timer after the lid stays open for LID_RESET_DEBOUNCE_SECONDS, pauses
--     on unplug (auto-disarms after UNPLUG_DISARM_MINUTES).
--   * Verifies Amphetamine's state after enabling and alerts on mismatch.

property startTailscale : false

on run argv
	set defaultHours to my readConfigValue("TIMED_HOURS", "8")
	set chosenHoursStr to defaultHours
	if (count of argv) > 0 then
		set rawArg to (item 1 of argv) as text
		set trimmedArg to do shell script "printf '%s' " & quoted form of rawArg & " | tr -d '[:space:]'"
		if trimmedArg is not "" then
			set chosenHoursStr to trimmedArg
		end if
	end if

	set isValidHours to (do shell script "printf '%s' " & quoted form of chosenHoursStr & " | grep -Eq '^[1-9][0-9]*$' && echo ok || echo bad")
	if isValidHours is not "ok" then
		set errMsg to "Invalid hours: '" & chosenHoursStr & "'. Enter a positive whole number (e.g. 4 or 8), or leave blank for default (" & defaultHours & "h)."
		display notification errMsg with title "Orca Clamshell BLOCKED" sound name "Basso"
		return errMsg
	end if
	set chosenHours to chosenHoursStr as integer

	set powerInfo to do shell script "pmset -g batt"
	set onAC to (powerInfo contains "'AC Power'")
	set battPct to my parseBatteryPercent(powerInfo)

	if not onAC then
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh log CO_BLOCKED " & quoted form of ("reason=battery batt=" & battPct & "%") & " >/dev/null 2>&1 || true"
		set msg to "Blocked: Unplugged (Battery " & battPct & "%). Plug in AC power for Clamshell Mode — Mac stays on normal sleep to save battery."
		display notification msg with title "Orca Clamshell BLOCKED" sound name "Basso"
		return msg
	end if

	set powerLabel to "AC Power (" & battPct & "%)"

	tell application "Amphetamine"
		if not running then launch
		if (session is active) then
			disable closed display mode
			end session
			delay 2
		end if
		start new session with options {duration:chosenHours, interval:hours, displaySleepAllowed:true}
		enable closed display mode
		set isActive to session is active
		set cdmOn to closed display mode enabled
	end tell

	if isActive and cdmOn then
		delay 1
		set sd to do shell script "pmset -g 2>/dev/null | awk '/SleepDisabled/{print $2; exit}'"
		if sd is not "1" then
			tell application "Amphetamine"
				disable closed display mode
				end session
				delay 2
				start new session with options {duration:chosenHours, interval:hours, displaySleepAllowed:true}
				enable closed display mode
			end tell
			delay 1
			set sd to do shell script "pmset -g 2>/dev/null | awk '/SleepDisabled/{print $2; exit}'"
		end if
	else
		set sd to "0"
	end if

	if startTailscale then
		try
			do shell script "/Applications/Tailscale.app/Contents/MacOS/Tailscale up"
		end try
	end if

	if isActive and cdmOn then
		do shell script "printf 'timed\n' > /tmp/orca-clamshell-mode && printf '%s\n' " & quoted form of (chosenHours as text) & " > /tmp/orca-clamshell-hours"
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh log CO_ON " & quoted form of ("mode=timed hours=" & chosenHours & " batt=" & battPct & "%") & " >/dev/null 2>&1 || true"
		set statusMsg to "ON for " & chosenHours & "h (resets on lid open) | " & powerLabel & " | Auto display OFF on lid close. Keep laptop ventilated."
		display notification statusMsg with title "Orca Clamshell ON"
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/lid-display-watcher.sh >/dev/null 2>&1 &"
		return statusMsg
	else
		set errMsg to "Warning: Expected active=true, closedDisplay=true but got active=" & isActive & ", closedDisplay=" & cdmOn & ". Open Amphetamine and confirm the Closed-Display warning dialog."
		display notification errMsg with title "Orca Clamshell CHECK" sound name "Basso"
		return errMsg
	end if
end run

on readConfigValue(varName, fallbackVal)
	try
		set cmd to "bash -c 'source /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell.conf 2>/dev/null || true; val=\"${" & varName & ":-}\"; if [ -n \"$val\" ]; then echo \"$val\"; else echo " & quoted form of fallbackVal & "; fi'"
		return do shell script cmd
	on error
		return fallbackVal
	end try
end readConfigValue

on parseBatteryPercent(battText)
	try
		set numStr to do shell script "echo " & quoted form of battText & " | grep -Eo '[0-9]+%' | head -n 1 | tr -d '%'"
		if numStr is "" then return -1
		return numStr as integer
	on error
		return -1
	end try
end parseBatteryPercent

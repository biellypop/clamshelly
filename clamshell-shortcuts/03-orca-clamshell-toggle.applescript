-- 03-orca-clamshell-toggle.applescript
-- Single-button Toggle for Apple Shortcuts / Raycast.
-- Turns OFF either timed (co/cd) or yolo (cy) mode; when turning ON, starts
-- AC-only timed mode using TIMED_HOURS from clamshell.conf.

on run
	set isArmed to false
	try
		do shell script "test -f /tmp/orca-clamshell-armed"
		set isArmed to true
	end try

	tell application "Amphetamine"
		set currentlyOn to false
		if running then
			set currentlyOn to (session is active) and (closed display mode enabled)
		end if
	end tell

	if currentlyOn or isArmed then
		tell application "Amphetamine"
			if running then
				disable closed display mode
				end session
			end if
		end tell
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/lid-display-watcher.sh stop >/dev/null 2>&1 || true"
		set cleanupStatus to do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-cleanup-sleep.sh || true"
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh log CT_OFF " & quoted form of ("result=" & cleanupStatus) & " >/dev/null 2>&1 || true"
		if cleanupStatus contains "WARN_SLEEP_DISABLED" then
			set msg to "Warning: Amphetamine OFF, but SleepDisabled is still 1. Check Amphetamine Power Protect."
			display notification msg with title "Orca Clamshell WARNING" sound name "Basso"
			return msg
		else if cleanupStatus contains "SLEEPING" then
			set msg to "Normal sleep restored (lid closed — putting Mac to sleep)."
			display notification msg with title "Orca Clamshell OFF"
			return msg
		else
			set msg to "Normal sleep restored (closed-display mode OFF)."
			display notification msg with title "Orca Clamshell OFF"
			return msg
		end if
	else
		set powerInfo to do shell script "pmset -g batt"
		set onAC to (powerInfo contains "'AC Power'")
		set battPct to my parseBatteryPercent(powerInfo)

		if not onAC then
			set msg to "Blocked: Unplugged (Battery " & battPct & "%). Plug in AC power for Clamshell Mode — Mac stays on normal sleep to save battery."
			display notification msg with title "Orca Clamshell BLOCKED" sound name "Basso"
			return msg
		end if

		set chosenHoursStr to my readConfigValue("TIMED_HOURS", "8")
		set isValidHours to (do shell script "printf '%s' " & quoted form of chosenHoursStr & " | grep -Eq '^[1-9][0-9]*$' && echo ok || echo bad")
		if isValidHours is not "ok" then set chosenHoursStr to "8"
		set chosenHours to chosenHoursStr as integer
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
			do shell script "printf 'timed\n' > /tmp/orca-clamshell-mode && printf '%s\n' " & quoted form of (chosenHours as text) & " > /tmp/orca-clamshell-hours"
			do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh log CT_ON " & quoted form of ("mode=timed hours=" & chosenHours & " batt=" & battPct & "%") & " >/dev/null 2>&1 || true"
			set msg to "ON for " & chosenHours & "h (resets on lid open) | " & powerLabel & " | Auto display OFF on lid close."
			display notification msg with title "Orca Clamshell ON"
			do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/lid-display-watcher.sh >/dev/null 2>&1 &"
			return msg
		else
			set msg to "Warning: active=" & isActive & ", closedDisplay=" & cdmOn & ". Check Amphetamine's Closed-Display warning dialog."
			display notification msg with title "Orca Clamshell CHECK" sound name "Basso"
			return msg
		end if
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

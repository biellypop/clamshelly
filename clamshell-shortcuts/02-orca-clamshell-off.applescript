-- 02-orca-clamshell-off.applescript
-- Safe Clamshell OFF & restore normal macOS sleep.

property stopTailscale : false

on run
	tell application "Amphetamine"
		if running then
			disable closed display mode
			end session
			set isActive to session is active
			set cdmOn to closed display mode enabled
		else
			set isActive to false
			set cdmOn to false
		end if
	end tell

	if stopTailscale then
		try
			do shell script "/Applications/Tailscale.app/Contents/MacOS/Tailscale down"
		end try
	end if

	do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/lid-display-watcher.sh stop >/dev/null 2>&1 || true"

	if (not isActive) and (not cdmOn) then
		set cleanupStatus to do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-cleanup-sleep.sh || true"
		do shell script "/bin/bash /Users/biennelle/orca/projects/Home/clamshell-shortcuts/clamshell-log.sh log CF_OFF " & quoted form of ("result=" & cleanupStatus) & " >/dev/null 2>&1 || true"
		if cleanupStatus contains "WARN_SLEEP_DISABLED" then
			set msg to "Warning: Amphetamine OFF, but SleepDisabled is still 1. Check Amphetamine Power Protect."
			display notification msg with title "Orca Clamshell WARNING" sound name "Basso"
			return msg
		else if cleanupStatus contains "SLEEPING" then
			set msg to "Normal sleep restored (lid closed — putting Mac to sleep)."
			display notification msg with title "Orca Clamshell OFF"
			return msg
		else
			set msg to "Normal sleep restored (session ended, closed-display mode OFF)."
			display notification msg with title "Orca Clamshell OFF"
			return msg
		end if
	else
		set errMsg to "Check Amphetamine: active=" & isActive & ", closedDisplay=" & cdmOn
		display notification errMsg with title "Orca Clamshell CHECK" sound name "Basso"
		return errMsg
	end if
end run

-- 04-orca-clamshell-status.applescript
-- Read-only status dashboard for Amphetamine, battery, pmset, Tailscale, and Orca.

on run
	tell application "Amphetamine"
		if running then
			set isActive to session is active
			set cdmOn to closed display mode enabled
			set dispSleepOk to display sleep allowed
			set secsLeft to session time remaining
		else
			set isActive to false
			set cdmOn to false
			set dispSleepOk to false
			set secsLeft to -3
		end if
	end tell

	set timeLabel to my formatRemaining(secsLeft)
	set battLine to do shell script "pmset -g batt | tr '\\n' ' '"
	set sleepDisabled to do shell script "pmset -g | awk '/SleepDisabled/ {print $2}' || true"
	if sleepDisabled is "" then set sleepDisabled to "0"

	set tsStatus to "not installed"
	try
		set tsStatus to do shell script "if [ -x /Applications/Tailscale.app/Contents/MacOS/Tailscale ]; then /Applications/Tailscale.app/Contents/MacOS/Tailscale status --self=false >/dev/null 2>&1 && echo 'connected' || echo 'stopped'; else echo 'not installed'; fi"
	end try

	set orcaRunning to "unknown"
	try
		set orcaRunning to do shell script "pgrep -xq Orca && echo 'running' || echo 'stopped'"
	end try

	set report to "Amphetamine session: " & isActive & " (" & timeLabel & ")" & linefeed & ¬
		"Closed-display mode: " & cdmOn & linefeed & ¬
		"Display sleep allowed: " & dispSleepOk & linefeed & ¬
		"pmset SleepDisabled: " & sleepDisabled & linefeed & ¬
		"Power: " & battLine & linefeed & ¬
		"Tailscale: " & tsStatus & linefeed & ¬
		"Orca: " & orcaRunning

	display dialog report buttons {"OK"} default button "OK" with title "Orca Clamshell Status"
	return report
end run

on formatRemaining(s)
	if s = -3 then return "no session"
	if s = -2 then return "app/date-based"
	if s = -1 then return "trigger-based"
	if s = 0 then return "indefinite"
	set mins to (s div 60)
	return (mins as string) & " min left"
end formatRemaining

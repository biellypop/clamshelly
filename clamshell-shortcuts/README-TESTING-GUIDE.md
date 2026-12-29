# Orca Clamshell Shortcuts & Testing Guide (MacBook Air M2)

All scripts in this folder are ready to copy into **Apple Shortcuts** (using the **Run AppleScript** action).

## Files in this folder
- [01-orca-clamshell-on.applescript](01-orca-clamshell-on.applescript) — Safe **ON** (blocks below 25% on battery, 2h cap on AC / 1h cap on battery, allows display sleep so screen can turn off)
- [02-orca-clamshell-off.applescript](02-orca-clamshell-off.applescript) — Safe **OFF** (disables closed-display mode and ends session)
- [03-orca-clamshell-toggle.applescript](03-orca-clamshell-toggle.applescript) — Single-button **Toggle** for the menu bar or a keyboard shortcut
- [04-orca-clamshell-status.applescript](04-orca-clamshell-status.applescript) — Read-only **Status & Safety** popup
- [05-orca-clamshell-test-check.sh](05-orca-clamshell-test-check.sh) — Read-only verification script to confirm display-off vs system-awake

---

## Step 1: One-Time Amphetamine Safety Setup
1. Open **Amphetamine → Settings → Sessions**:
   - Turn **ON** `End Session On Low Battery` and set it to **`20%`** (protects against full drain even if the Shortcut isn't used).
   - Toggle `Allow System to Sleep When Display is Closed` off and back on. In the warning popup, check **Do Not Show This Message Again** so Apple Shortcuts never freezes on a dialog.
2. *(Recommended on Apple Silicon M2)* Install **Power Protect** from Amphetamine's prompt / https://x74353.github.io/Amphetamine-Power-Protect so plugging or unplugging power doesn't drop closed-display mode.
3. *(Optional for 24/7 plugged-in safety)* Cap charging at 60–80% using [`batt`](https://github.com/charlie0129/batt) (`brew install batt`).

---

## Step 2: Add to Apple Shortcuts (~2 minutes)
For each `.applescript` file you want (`Toggle`, `ON`, `OFF`, `Status`):
1. Open the **Shortcuts** app on your Mac and click **+**.
2. Search for **Run AppleScript** and drag it into the editor.
3. Paste the contents of the `.applescript` file.
4. Click the Shortcut name at the top to rename it (e.g., `Orca Clamshell Toggle`).
5. Click the **ⓘ** (Details) icon on the right:
   - Check **Pin in Menu Bar** (for quick access).
   - Optionally assign a **Keyboard Shortcut**.
6. Run it once so macOS asks for permission to let **Shortcuts** control **Amphetamine** → click **Allow**.

---

## Step 3: How to Test Safely (5-Minute Verification)

> [!IMPORTANT]
> Plug into **AC power** and keep the MacBook Air on an open desk (never in a bag or sleeve) while testing.

### Test A — Verify Display Sleep vs. System Awake
1. Run **`Orca Clamshell ON`** (or `Toggle`).
2. Run the check script in Terminal:
   ```bash
   bash ~/orca/projects/Home/clamshell-shortcuts/05-orca-clamshell-test-check.sh
   ```
3. Confirm you see:
   - `active=true, closedDisplay=true, displaySleepAllowed=true`
   - `PreventUserIdleSystemSleep 1` (Mac stays awake)
   - `PreventUserIdleDisplaySleep 0` (Display is **allowed to turn off**!)
   - Amphetamine lists `"Amphetamine (Single-Use - System)"` and **NOT** `Display`.

### Test B — Verify Lid-Closed Orca Survival
1. Leave a harmless heartbeat command running in Terminal:
   ```bash
   while true; do date >> /tmp/orca-clamshell-test.log; sleep 5; done
   ```
2. Close the MacBook lid completely for **60 seconds**.
3. Open the lid and press `Ctrl+C` to stop the heartbeat.
4. Run both:
   ```bash
   tail -n 20 /tmp/orca-clamshell-test.log
   bash ~/orca/projects/Home/clamshell-shortcuts/05-orca-clamshell-test-check.sh
   ```
5. **Pass criteria:** Timestamps in `/tmp/orca-clamshell-test.log` appear every ~5 seconds with **no 60-second gap**, and `pmset -g log` shows **no `Entering Sleep`** during that minute.

### Test C — Verify Low-Battery Guard
- When on battery at **≤ 25%**, run **`Orca Clamshell ON`** — it should refuse and show **`Orca Clamshell BLOCKED`** without turning on closed-display mode.

### Test D — Verify Restore
1. Run **`Orca Clamshell OFF`** (or `Toggle`).
2. Run `05-orca-clamshell-test-check.sh` and confirm:
   - `active=false, closedDisplay=false`
   - `SleepDisabled` is not `1`.

---

## Emergency Restore (If Anything Gets Stuck)
Run this in Terminal to immediately restore normal macOS sleep:
```bash
osascript -e 'tell application "Amphetamine" to (disable closed display mode) & (end session)'
sudo pmset -a disablesleep 0   # only needed if you ever toggled pmset directly
```

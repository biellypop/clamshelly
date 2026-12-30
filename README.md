# clamshelly

AC-only **Clamshell Mode** toolkit for **macOS (Apple Silicon)** using **Amphetamine**, **Power Protect**, and **Raycast** script commands—with a safe timed mode, a separate no-timer desk mode (`cy`), automatic unplug pause/disarm, Power Protect race safeguards, and an AM/PM history log with automatic garbage collection.

[![Interactive Clamshell Simulator Preview](docs/preview.png)](https://biellypop.github.io/clamshelly/)

> **Interactive Simulator:** [Open Live Demo](https://biellypop.github.io/clamshelly/) · [View `docs/index.html`](docs/index.html)  
> *(GitHub READMEs strip inline `<script>` / interactive HTML for security, so the live simulator is embedded as a preview image above and hosted directly via GitHub Pages from `docs/index.html`.)*

---

## Raycast Aliases

| Alias | Script | What it does |
|---|---|---|
| **`co [hours]`** | `raycast-scripts/clamshell-on.sh` | Safe **timed** Clamshell ON (AC-only, default `8h`). Screen turns off on lid close; opening the lid for `5s+` safely resets the timer. Pass an optional whole number to override (e.g. `co 4`). |
| **`cd`** | `raycast-scripts/clamshell-display-off.sh` | Same as `co`, plus turns the screen off immediately (even while lid is open). |
| **`ct`** | `raycast-scripts/clamshell-toggle.sh` | Toggles Clamshell ON/OFF (stops either `co` or `cy`; starts timed `co`). |
| **`cy`** | `raycast-scripts/clamshell-yolo.sh` | **Clamshell YOLO** — Mac mini / Desk Mode (**no timer**, AC-only). Open, ventilated desk only. |
| **`cf`** | `raycast-scripts/clamshell-off.sh` | Stops **everything** (even while plugged in), clears Computer Use holds, waits for Power Protect, and puts a closed lid straight to sleep. |
| **`cs`** | `raycast-scripts/clamshell-status.sh` | Shows mode (`OFF` / `timed` / `yolo`), defaults, lid state, `SleepDisabled`, watcher status, grouped idle-sleep blockers, Tailscale, Orca, `batt`, and the last 10 AM/PM log entries. |
| **`ch`** | `raycast-scripts/clamshell-help.sh` | Plain-English cheat-sheet of all aliases and current `clamshell.conf` values. |

---

## Safety Nets & Race Fixes

- **AC-only start:** `co`, `cd`, `ct`, and `cy` refuse to start while unplugged.
- **Unplug pause + auto-disarm:** Unplugging disables Amphetamine immediately and sleeps if the lid is closed. Replugging within **`30m`** resumes your mode automatically; leaving it unplugged **`30m+`** disarms back to normal Mac defaults.
- **Closed-lid sleep safeguard (`clamshell-cleanup-sleep.sh`):** Waits `OFF_SLEEP_WAIT_SECONDS` (**`3s`**) after stopping Amphetamine so Power Protect finishes restoring `SleepDisabled = 0`, then runs `pmset sleepnow` only when the lid is closed with no external display attached. Avoids the Power Protect timing race and stale `PreventUserIdleSystemSleep` blockers (like stuck app assertions).
- **Restart race fix:** Ending an existing session and waiting **2 seconds** before starting a new one prevents Power Protect's async `disable` from overwriting `enable` and leaving `SleepDisabled = 0`.
- **Lid-open reset debounce:** Resets the timed countdown only after the lid stays open for `LID_RESET_DEBOUNCE_SECONDS` (**`5s`**), so quick peeks never trigger a reset race.

---

## Configuration (`clamshell-shortcuts/clamshell.conf`)

One file controls every script:

```bash
TIMED_HOURS=8                  # Default session length for co / cd / ct
LID_RESET_DEBOUNCE_SECONDS=5   # Lid must stay open this long to reset timer
OFF_SLEEP_WAIT_SECONDS=3       # Wait for Power Protect before closed-lid sleep
UNPLUG_DISARM_MINUTES=30       # Auto-disarm if left unplugged on battery
LOG_RETENTION_DAYS=14          # History log auto-GC age limit
LOG_MAX_LINES=500              # History log auto-GC line limit
```

---

## History Log & Garbage Collection

Every event (`CO_ON`, `CY_ON`, `CF_OFF`, `LID_OPEN_RESET`, `UNPLUG_PAUSE`, `AC_RESUME`, `UNPLUG_DISARM`, `EXPIRY_OFF`, `SLEEP_NOW`, etc.) is recorded in **12-hour AM/PM time** by `clamshell-shortcuts/clamshell-log.sh` to `clamshell-shortcuts/logs/history.log` (gitignored).

- Auto-GC runs on every write (drops entries older than `LOG_RETENTION_DAYS` and caps at `LOG_MAX_LINES`).
- View recent entries: `cs` or `./clamshell-shortcuts/clamshell-log.sh show 10`
- Run GC manually: `./clamshell-shortcuts/clamshell-log.sh gc`

---

## Setup Notes

1. Install **Amphetamine** and **Amphetamine Power Protect** (see [`clamshell-shortcuts/README-TESTING-GUIDE.md`](clamshell-shortcuts/README-TESTING-GUIDE.md)).
2. Enable **End Session On Low Battery (`20%`)** in Amphetamine → Settings → Sessions as a hardware backup.
3. Optional: cap battery charging at 80% with [`batt`](https://github.com/charlie0129/batt).
4. Add `raycast-scripts/` to **Raycast → Settings → Script Commands** and assign aliases `co`, `cd`, `ct`, `cy`, `cf`, `cs`, `ch`.
5. **Portability note:** Scripts currently reference `/Users/biennelle/orca/projects/Home/...` — replace that path with your own repo path if cloning onto another Mac.

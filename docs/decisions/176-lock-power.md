# 176 Lock: the devices and battery entry as one Power card
Status: accepted (LD1: you, 2026-12-10: "yes LD1 perfect") · Source: you (2026-12-10: "lock screen devices/battery thing could use some design rework") + inferred (marked)

**Decision (you picked LD1):** the lock's `battery` entry is one card "Power". The laptop is the hero: its percent in display type, "This laptop" and the time left, its stepped battery glyph (Power.glyphOf), a 6 px level bar. Below, every listed connect device with a battery is a 48 px ring (its glyph inside, the percent and name under it, four to a row): charging turns the arc primary with a bolt badge; an away device stays, as a dashed dimmed ring with "away" (inferred: it had a battery, `last_charge`). Wireless peripherals (mouse, keyboard, headset, controller) only at "full", as rings after the devices. Tones from BatteryTone (low peach, critical error, charging primary), as the bar. Mockup `docs/designs/mockups/LockDevices.dc.html`.
- Supersedes 175's lock part (PL2: one battery row per listed device in reach; away ones left the card) and the old list's error-red below 15 %.
- Not picked, not built (mockup only): LD2 a line under the date, LD3 a Devices card like weather, LD4 only what matters.
- Inferred: no `[lock.battery] look` key; the list is replaced, not kept as an option (it had no use you named). Devices still follow `[connect] devices` and `[connect.menu] max_rows`.

**Why:** the list read like a spreadsheet: the laptop's glyph was the same at 9 % and 82 %, charging was nearly invisible, away devices vanished and low used another colour than the bar.

**Built (shell branch `try`):** `shell/designs/minimal/LockBatteryCard.qml` (the card), `battery/BatteryRing.qml` (a ring), `connect.js` `lockDevices`; gallery LockPower (A one device, B three with one charging and one away, C the laptop low, B at glance, a desktop), ConnectLock.

**Flaws:**
- Names elide at a quarter of the card ("MX Master…"); rings are new on the lock.
- The hero costs about 40 px even when nothing is wrong; a fifth ring adds a row.
- An away device shows no level (only "away"); its last charge is in state but not drawn.

**Open:**
- Whether away devices should show their last charge or how long ago they were seen.

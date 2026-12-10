# 176 Lock: the devices and battery entry, LD3 Devices card by default, LD1 Power card as an option
Status: accepted (LD1: you, 2026-12-10: "yes LD1 perfect"; then LD3 as the default: you, 2026-12-10: "for lock screen id like the LD3 thing as default after all, in person the LD1 isnt as nice") · Source: you (2026-12-10: "lock screen devices/battery thing could use some design rework") + inferred (marked)

**Decision (you picked LD3 as the default, LD1 stays):** `[lock.battery] look = "devices" | "power"`, default `"devices"`. Mockup `docs/designs/mockups/LockDevices.dc.html`.
- **`devices` (LD3, default):** a "Devices" card like weather and media. The laptop is the hero: its percent in display type, "This laptop" (" · low" in peach when low) and the time left, a 32 px battery glyph (Power.glyphOf, turned on its side) over a soft light in primary (peach when low, error when critical), like the weather card's. A hairline, then one row per battery: glyph, name, "charging" in primary, percent, a 3 px level bar under the name. Away devices stay as rows at half opacity: "away · 58 % 2 h ago" (connect's `last_charge` and `last_seen_ms`; no "ago" when never seen). Answers 176's open question (an away device's last charge).
- **`power` (LD1):** one card "Power". The laptop as the hero: percent in display type, "This laptop" and the time left, its stepped battery glyph, a 6 px level bar. Below, every battery is a 48 px ring (its glyph inside, the percent and name under it, four to a row): charging turns the arc primary with a bolt badge; an away device a dashed dimmed ring with "away" (inferred).
- Both: every listed connect device with a battery, in the `[connect] devices` order, at most `[connect.menu] max_rows`; wireless peripherals (mouse, keyboard, headset, controller) only at "full", after the devices. Tones from BatteryTone (low peach, critical error, charging primary).
- **Spacing (you, 2026-12-10, on why LD1 looked worse in person: "maybe bc of the big gaps and lack of them on other parts of it"):** inside both cards every gap is the card's one gap (Look `space.sm`, as the other lock cards), the hero's own gap `space.md`; LD1 lost its odd 10 px hero gap and the 14 px gap above the rings.
- **Order (you, 2026-12-10: "first the static stuff and then the variable stuff, so calendar and notifications need to be on bottom"):** the drawer's cards follow `[lock] entries` (already so); the documented order and the examples become `["clock", "date", "password", "weather", "battery", "media", "calendar", "notifications"]`. The built-in default `["clock", "date", "password"]` has no cards, so it is unchanged (no entry added or dropped).
- Supersedes 175's lock part (PL2: one battery row per listed device in reach; away ones left the card) and the old list's error-red below 15 %.
- Not picked, not built (mockup only): LD2 a line under the date, LD4 only what matters.

**Why:** the list read like a spreadsheet: the laptop's glyph was the same at 9 % and 82 %, charging was nearly invisible, away devices vanished and low used another colour than the bar. LD1 in person: uneven gaps; LD3 reads like the cards around it.

**Built (shell branch `try`):** `shell/designs/minimal/LockBatteryCard.qml` (picks the look), `battery/LockBatteries.qml` (what both show), `battery/BatteryDevicesCard.qml`, `BatteryDeviceRow.qml`, `BatteryGlow.qml` (LD3), `battery/BatteryPowerCard.qml`, `BatteryRing.qml` (LD1), `connect.js` `lockDevices`; config `LockBattery` in `crates/core/src/model/lock.rs` (`state.lock.battery`); gallery LockDevices and LockPower (one device; three with one charging and one away, plus a mouse; the laptop low; three at glance; a desktop without UPower), LockLaptop (the drawer in the new order), ConnectLock.

**Flaws:**
- LD3 still grows with each device (about 30 px a row); the tallest look.
- LD1: names elide at a quarter of the card; the hero costs about 40 px even when nothing is wrong; a fifth ring adds a row.
- The glow takes WeatherLook's strength; a second copy of WeatherGlow's shape (inferred: kept separate rather than reshaping the weather one).
- Your config lists its own `entries` (`media` before `weather`, `battery` second to last): the new order needs your config changed.

**Open:**
- Whether LD3 needs a cap on rows (`max_rows` applies to devices only, not peripherals).

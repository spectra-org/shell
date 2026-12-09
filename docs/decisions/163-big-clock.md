# 163 Big clock: the lock's clock on an unoccupied monitor
Status: done (shell v0.10.0; tested live by you 2026-12-06: "yes that works fine i like it"; picked 2026-12-06: "BC3 is fun and i want it BH1, and we already have a move widget to other monitor if window occupies it functionality, just didnt use it much after building it"); changed 2026-12-09 on `bigclock-still` (still, at the lock's place), live test pending · Source: you (2026-12-06: "work on another widget kind of thing, i want to have the lock screen like big clock on an unoccupied monitor at al times"; the pick above) + inferred (the variants, the config, the defaults below)

**Decision:** a desktop widget that draws the lock's clock and date on one configured monitor, under windows, drifting against burn-in, and moving to a free monitor while its own is busy. Mockup `docs/designs/mockups/BigClock.dc.html` (DP-3 at real scale).

**Picked (you):** **BC3** (the lock's clock and date, BC1, drifting) on **BH1** (the desktop layer, under windows), with the widgets' existing follow (120's follow modes, 056): you overruled the mockup's "no follow" ("we already have a move widget to other monitor if window occupies it functionality").

**How it works (built):**
- `[clock.widget] enable = true` (off by default), `monitor` (a role, spec or port; default `main` like the other widgets; one that matches nothing: the main monitor).
- The face is `LockEntry` `clock` and `date` with `large` (the split lock's `clockLarge` 176 Light, the date in capitals, 16 px apart): one look for both.
- **Drift** (`drift = true`, default; superseded 2026-12-09: off by default, around the lock's place, see Changed): a figure-eight around the centre (x = sin a, y = sin 2a), one loop every 120 minutes, ±10 % of the screen each way (±256 × ±144 px on 2560 × 1440); the minute ticks it (SystemClock, minutes precision), each step at most ~26 px, glided in 600 ms. `drift = false` centres it. The window is the face plus that room, fixed per screen; the input region is the face.
- **Follow:** the DesktopWidget/Placement mechanism as for weather, media, calendar, home, with `follow = "busy"` as the default (inferred; the others default to `"covered"`): any window on its workspace sends it to the centre of the first free monitor (`follow_monitors`, else every monitor left to right), back home when its workspace is empty. "covered" would move it when a window overlaps its drifting rectangle, so it could hop as it drifts. `"covered"` and `"off"` stay options.
- **Modes:** `[clock.modes]` as `[weather.modes]` (`"normal"|"hidden"`); `locked` hides it unless set `"normal"` (the lock has its own clock). Sharing shows it: the time is not private. Gaming: a game on its monitor makes it busy, so it moves to a free one.

**Why:** "lock screen like big clock" is the split lock's clock; a monitor with nothing on it is wallpaper most of the day.

**Changed 2026-12-09 (you: "i dont like that the bg clock moves around and is on a different position than the one on the lock screen that gets above it when i lock the screen/s. fix that and make it not move when i extend/retract the drawer"):**
- **Drift off by default** (`drift = false`; the option stays, now a figure-eight around the lock's place, kept half the lock's inset from the left edge).
- **The lock's place:** on its monitor the clock and date sit at exactly the pixels of the split lock's clock and date there: the lock's left group (`LockClockGroup`, one piece both draw) with that monitor's lock entries, the field's room kept but not drawn where the lock puts the field, one size down below `[look] compact_below` (168). So the clock is left-aligned at 8.6 % of the width, no longer centred. Moved to another monitor (follow), it takes that monitor's lock place. A monitor whose lock has no `clock` entry: centred on the screen (inferred).
- **Never moves with the dock or the bar:** its window covers the whole screen and ignores reserved space (exclusive zone -1), as the lock does; only the face takes input.
- Checked: gallery BigClockLock(NoField) and BigClockLockLaptop(NoField) (2560 × 1440, 1536 × 960) overlay both clocks, offset 0 px; `tools/bigclock-test` (headless sway) keeps the face's place with a 0 and a 384 px dock zone.
- Inferred: with `[lock] input = "focused"` the field's monitor is known only at the lock, so the big clock assumes no field; locking while focused on its monitor puts the lock's clock 54 px higher (2560 × 1440). With drift on the clock is under the lock's only at the loop's start. A full-screen transparent layer per shown clock (a little compositing, no input outside the face).

**Flaws:**
- "At all times" holds only while some monitor is free: with windows everywhere it stays where it last was, under the windows.
- Drift and the Light weight lower burn-in on an OLED, they don't remove it; no night dim.
- The bar's clock entry on that monitor shows the time too.
- The drift is computed from minutes since the epoch: the same place on every screen at the same minute, and not tied to local time.
- (2026-12-09) Left-aligned at the lock's place, the clock sits left of centre on the free monitor rather than in the middle of it.
- Moving to the main monitor's centre puts a 176 px clock behind your next window there (busy only checks the moment it arrives).
- The live behaviour (moving with real windows, the glide, the lock) is not tested yet; the load check ran on a headless sway with a fake daemon.

**Open:**
- BC2's glance (next event, weather), BC4 (huge, seconds) and BH2 (overlay) stay unbuilt options.
- Whether the default `monitor` should be `right-of-main` (falls back to main when there is none).
- A night dim (`dim_after`) if one of your monitors is OLED.
- Whether the bar hides its clock entry on the monitor showing the big clock.

# 163 Big clock: the lock's clock on an unoccupied monitor
Status: proposed · Source: you (2026-12-06: "work on another widget kind of thing, i want to have the lock screen like big clock on an unoccupied monitor at al times") + inferred (the variants, the layers, the config, the recommendation)

**Decision (inferred, to pick):** a desktop widget that draws the lock's clock on one configured monitor, default `right-of-main` (your DP-3, the monitor with no widgets). Mockup `docs/designs/mockups/BigClock.dc.html`, DP-3 at real scale (2560 × 1440):
- **BC1 the lock's clock, centred:** `clockLarge` 176 Light and the date in capitals (`title`, 2 px tracking), as the split lock draws them, centred.
- **BC2 the lock's composition with a glance** (recommended): the lock's left column (8.6 % in, centred vertically), the password field replaced by the next event (as the lock's calendar card) and one weather line; the lines are lock entry names (`entries`).
- **BC3 drift:** BC1 moving a few px a minute along a slow figure-eight (±10 % of the screen, one loop an hour) against burn-in; an option on every look.
- **BC4 huge:** the digits at 600 px Light filling the width, a 2 px seconds line, the date at `headlineLarge` (needs a new Look role); seconds `"off" | "line" | "digits"` on any look.
- **BH1 desktop** (recommended): the Bottom layer like the other desktop widgets, under windows; `hide = "busy"` (default) fades it out while any window is on that workspace, `"covered"` only when overlapped, `"never"`.
- **BH2 overlay:** over windows, `dim = 0.35` while a window is under it, no input region; hidden over a fullscreen window and on the game's monitor.

**Modes:** locked: hidden (the lock has its clock). Gaming: BH1 stays (a game covers it), BH2 hides on the game's monitor. Sharing: the clock, date and weather stay (not private); the event line follows the calendar's `[modes] sharing` ("busy" default: "14:00 Busy"; "hidden" drops it). `[clock] modes` per mode as `[weather] modes`.

**Config sketch (inferred):**
```toml
[clock.widget]
enable = true            # off by default
monitor = "right-of-main"
look = "lock"            # "lock" (BC1, BC2) | "huge" (BC4)
position = "left"        # "left" | "center"
entries = ["clock", "date", "event", "weather"]
seconds = "off"          # "off" | "line" | "digits"
drift = true
layer = "desktop"        # "desktop" | "overlay"
hide = "busy"            # desktop: "busy" | "covered" | "never"
dim = 0.35               # overlay
```

**Recommendation (inferred):** BC2 + BH1 with `hide = "busy"` and drift on: the lock you picked (093, LK3) minus the field, never half covered, nothing over your work. BH2 only if "at all times" means over windows.

**Why:** "lock screen like big clock" is the split lock's clock; a monitor with nothing on it is wallpaper most of the day.

**Flaws:**
- BH1 is not "at all times": a window parked on DP-3 hides it until moved. BH2 is, but draws text over text and lands in every screenshot and recording of that monitor.
- A static light clock on an OLED burns in; drift and the Light weight only lower the risk. Drift also moves BC2 off the lock's 8.6 % line.
- BC2's weather line repeats the dock on DP-2; the event line is private and needs the calendar's sharing rule in a second place.
- BC4's 600 px is off the type scale; its seconds line redraws every second.
- The bar on DP-3 already shows the time (the clock entry is on every monitor).
- Static mockup: filled style, dark scheme, no wallpaper-derived colours, no motion (the fade, the drift).

**Open:**
- Which look and layer (and which as options, 126).
- Which of your monitors are OLED (decides the drift default and a night dim, `dim_after`).
- Where it lives: its own `crates/clock` feature with `[clock]`, or under `[lock]` (`[lock.widget]`) since it reuses LockEntry.
- Whether it follows the media/weather "Show on" picker (120); inferred no: a clock in a fixed place.
- Whether the bar hides its clock entry on that monitor.

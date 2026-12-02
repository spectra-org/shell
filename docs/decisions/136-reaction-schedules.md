# 136 Reaction schedules: time slots, sun times, random values
Status: done (merged 2026-11-27, spectra 0.3.0) · Source: you (2026-11-25, gaps "Later" and 127's next phase: time windows as conditions, `time = "06:00-11:00"`, later sunrise/sunset; values with randomness `{ random = [sets…], every = "45m" }` re-rolled while the mode is on; morning/day/evening modes switching wallpaper sets (128) and theme mode; overlaps by priority; `rules explain` shows the active slot and the next change); you (2026-11-27): SC1, SC2 later; random never repeats in a row; schedules are not specific to wallpapers; during a share, what is permitted is decided by the share settings, not by schedules + inferred (the shapes, the timer, the hand-change rule, days on the window's start day)

**Decision:** schedules are ordinary 127 modes. Three additions to the engine and two new settings, no new subsystem: (1) a short string form of `time` with sun times, (2) a `random` setting value resolved by the engine, (3) an exact next-change timer. The features register `wallpaper.group` (128's planned setting) and `theme.mode`.

## What existed (master, 2026-11-27)
- `time = { from, to }` (`"HH:MM"`, `[from, to)`, across midnight when `to < from`) and `days = [...]` were built and tested (`crates/rules/src/model/cond.rs`, `engine/eval.rs`); the clock is injected (`Engine::new(c, clock)`).
- Re-evaluation: a 20 s poll (`TIME_TICK`) while any time condition exists; no "next change" known or shown.
- Not built: `wallpaper.group` (only the hook `spectra_wallpaper::sets::apply_set`), any theme mode setting (`[theme] mode` is config only).

## Shape
- **Time, short form:** `time = "06:00-11:00"`; the table form stays (`{ from, to }`), both take the same endpoints: `"HH:MM"`, `"sunrise"`, `"sunset"`, with an offset (`"sunset-30m"`, `"sunrise+1h"`). DST: windows are judged on the local wall clock each time, so a boundary in a skipped hour switches at the first minute after it.
- **Days with midnight windows (inferred; a behaviour change):** a `days` beside a `time` in the same `all` is judged on the day the window started, so `{ all = [{ time = "22:00-02:00" }, { days = ["fri"] }] }` runs Fri 22:00 to Sat 02:00 (before: it ended at midnight). A `days` anywhere else means today, as before.
- **Sun times:** computed locally (NOAA formula in `crates/rules`) from `[reactions] location = "lat,lon"`. Never geocoded or looked up by IP, so no network at all. No location: a sun endpoint is a config error (the mode or rule is left out with a warning naming `[reactions] location`). Polar day or night (no sunrise that day): the window is false.
- **Random values (you: no repeat in a row):** any setting's value in a mode's `set` may be `{ random = [v1, v2, …], every = "45m" }` (`s`, `m`, `h`; at least 1 min); each element is checked against the feature's type, the engine picks one and the feature only sees the pick. Rolled when the mode starts winning that setting; `every` re-rolls while it wins (no `every`: once per start); never the same value twice in a row while the list has two or more. When the mode stops, its roll is dropped. The RNG is injected (tests seed it); the last roll and its time are kept in `<state>/spectra/rules.json`, so a daemon restart (`tools/dev --watch` restarts it on every build) keeps the pick until `every` is due.
- **New settings:** `wallpaper.group = "<set>"` (128; a soft name; applied as a pick of that set; the picks from before the first held set come back when no mode holds one any more). `theme.mode = "auto" | "dark" | "light"` (overrides `[theme] mode` for `source = "wallpaper"`; with `source = "scheme"` the scheme file decides, logged once). Maybe later: `theme.scheme`, `theme.variant`.
- **Changes by hand (inferred from you: "schedules are not specific to wallpapers"):** a feature applies a setting when its resolved value changes; whatever the user changes by hand in between (a wallpaper pick, another set from the launcher) stays until that setting's next scheduled change (the next roll or slot change), then the schedule applies again. A rule for every feature that registers a setting, not wallpaper logic; a daemon restart re-applies nothing the user already changed (the wallpaper keeps a hand-changed set showing).
- **Sharing (you: "depends on if it is permitted or not of the share settings"):** schedules add no sharing logic. The share privacy (130: `privacy.wallpaper`, the safe wallpaper on shared monitors, the per-share overrides) and any user mode (e.g. one holding `theme.hold`) decide; a scheduled change is applied like any other change under them. Priority as usual: sharing (100) and the other presets outrank schedule slots (5 in the examples). By hand: `spectra mode evening on|off|auto` as any mode.

## Explain, check, timer
- `rules explain`: each mode with a time condition gets `next` (when its condition flips next: `until 18:00`, `from sat 06:00`); each random setting its pick, when it was rolled and the next roll; one line `next change: 18:00 evening on`. `rules check` (and every config check) reports bad endpoints, sun endpoints without a location, an empty `random`, `every` under 1 min.
- **Timer:** the engine computes the next boundary of every time condition (and every roll) from the injected wall clock and sets an exact deadline (switches land on the minute), and keeps the 20 s poll as a safety net: the monotonic clock stops during suspend and does not see clock or zone changes, so after a resume, a DST step or `timedatectl` the poll catches up within 20 s. No logind dependency (Later).

## Variants (full TOML)
**SC1, plain modes (picked):** one mode per slot, nothing new beyond the pieces above.
```toml
[reactions]
location = "48.2,16.4"

[modes.morning]
label = "Morning"
priority = 5
hidden = true
active_while = { time = "06:00-11:00" }
set = { "theme.mode" = "light", "wallpaper.group" = "calm" }

[modes.day]
label = "Day"
priority = 5
hidden = true
active_while = { time = "11:00-sunset" }
set = { "theme.mode" = "auto", "wallpaper.group" = { random = ["forest", "mountains", "city"], every = "45m" } }

[modes.evening]
label = "Evening"
priority = 5
hidden = true
active_while = { time = "sunset-06:00" }
set = { "theme.mode" = "dark", "wallpaper.group" = "night" }
```
Trade-off: no new concept and each slot is toggleable by hand; but gaps and overlaps between slots are yours to avoid (each boundary is written twice).

**SC2, a schedule table:** sugar compiled into hidden modes (`daylight.morning` …); each slot runs until the next one's `from`.
```toml
[schedules.daylight]
priority = 5
slots = [
  { name = "morning", from = "06:00", set = { "theme.mode" = "light", "wallpaper.group" = "calm" } },
  { name = "day", from = "11:00", set = { "theme.mode" = "auto", "wallpaper.group" = { random = ["forest", "mountains", "city"], every = "45m" } } },
  { name = "evening", from = "sunset", set = { "theme.mode" = "dark", "wallpaper.group" = "night" } },
]
```
Trade-off: no gaps or overlaps by construction; a new top-level key and a second way to write the same modes.

**SC3, rules on clock edges:** `time.at` triggers firing one-shot actions. Edges drift (a restart or suspend across 06:00 misses the switch) and the 45 min re-roll needs its own trigger; 127 recommends levels over edges.

**Pick (you, 2026-11-27):** SC1. SC2 stays Later (sugar over the same modes).

**Flaws:**
- Wallpaper sets change on their own: a picture picked by hand lasts only until the next roll or slot change.
- Sun times need `[reactions] location`; your `[weather] location` is unset (IP lookup) and is not reused.
- `theme.mode = "light"` on a dark wallpaper with `source = "wallpaper"` gives a light scheme from a dark picture (098 judged mode from brightness); it may look washed out.
- The days-on-start-day rule changes what an existing `all = [time across midnight, days]` means.
- Persisting rolls adds a small state file to the engine, which was pure config + memory so far.
- With `[theme] source = "wallpaper"` and `wallpaper.group` both scheduled, every roll also recolours the desktop (one 200 ms fade every 45 min).
- The next change in `explain` assumes the other modes stay as they are.

**Open:** the slots' times and set names are yours.

**Progress (2026-11-27, branch `schedules`):** built and tested: the window's short form and sun ends (`src/model/time.rs`, `src/sun.rs`), days from the window start, `[reactions] location`, the next-boundary deadline beside the 20 s poll, `next`/`next_change` in `explain`; `theme.mode` (theme feature, subscribed at start so the first settings are never missed); `random` values with saved picks (`rules.json`), outranked picks waiting; `wallpaper.group` applied on change with the picks from before kept in `wallpaper.json` (`held_before`). Decided while building (inferred): a saved pick without `every` survives a restart for a day; after a restart a set already showing under the held name is left as it is (a hand change survives too); `every` is 1 min to 7 days. Not live-tested on your desktop.

**Later:** SC2's `[schedules.<name>] slots` sugar; dawn/dusk (civil twilight) endpoints; a logind resume signal for instant catch-up; `random` weights or shuffle; `theme.scheme` per slot; a `time.at` trigger for one-shots; reusing a `"lat,lon"` `[weather] location`; the settings view showing the day's slots as a strip.

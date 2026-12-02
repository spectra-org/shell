# 029 SHARING mode + indicator (milestone 2a)
Status: done · Source: you + inferred

**Decision:**
- Milestone 2 is split. **2a** = detect sharing (009), a `SHARING` mode, and an indicator. **2b** = notifications (026, 027) and hiding popups while sharing.
- `SHARING` is a second mode next to `GAMING`, and both can be on at once (020). Manual switch: `spectra mode sharing on|off|auto`.
- **Indicator on the comms monitor** (you, option c). Set in config: `[monitors] comms = "DP-3"`, the first piece of 025.
- **No comms configured, or that monitor is missing → indicator on every monitor.**
- The indicator is a thin strip that **reserves space**, so it never covers a call (025).

**Protocol:** `state` gains a `sharing` field. It's additive, so it stays v1. Rule from now on: add fields without a bump, and bump only on breaking changes (017).

**Flaws:**
- Roles only cover `comms` so far. Stats still use "right of the game" (024) until roles are finished.
- The mode-conflict rule (020) is still not needed: GAMING and SHARING don't contradict each other yet. It gets decided in 2b.
- A strip on every monitor (the fallback) costs a few pixels of height on all screens while sharing.
- ~~Manual `mode sharing on` shows the strip on every monitor~~ → fixed by 032 (falls back to `roles.comms`).

**Open:**
- Your OK on the manual-mode behavior above (checked at acceptance).
- Stats panel and strip share the top-right corner of the comms monitor. Check how it looks at acceptance.

**Result (2026-10-23):** monitor, region and window shares, plus gaming + sharing together, all pass. The strip shows only on DP-3 with `[monitors] comms = "DP-3"`. Manual `mode sharing on` → every monitor (known flaw, kept).

**Superseded (101, 2026-11-23):** the strip is deleted (you: "I hate that"); the indicator is the bar chip of 101, `[sharing.indicator]` (`monitors = "comms"` keeps this rule).

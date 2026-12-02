# 032 Monitor roles in the daemon (milestone 4)
Status: done · Source: you ("go ahead") + inferred

**Decision:** Implements 025. A new module `monitors` resolves roles from config plus live monitors and publishes them. `state` gains `roles: {main, comms, media}` (additive, so v1 stays, 029 rule).

**Config:** `[monitors] main / comms / media`. Each value is either:
- a port name, e.g. `"DP-3"`, or
- `"desc:<start of description>"`, e.g. `"desc:AOC CQ27G4"`. This is Hyprland's own syntax, and it survives cable swaps.

**Resolution:**
- A role maps to an **existing** monitor, otherwise `null`.
- `main` defaults to the largest monitor.
- `comms` and `media` default to `null`.

**Users of roles:**
- The sharing indicator uses `roles.comms`, replacing sharing's own `comms` setting. Same config key, now owned by `monitors`.
- QML falls back to `roles.comms` when there's no detected share (manual `mode sharing on`). This fixes the 029 flaw.
- Stats keep "right of the game" (024) for now.

**Flaws:**
- Two roles can point at the same monitor. Allowed, no check.
- A `desc:` that matches several monitors (two identical models) → the first match by position. Use the full description with the serial to disambiguate.
- `sharing.indicator` and `roles.comms` now say the same thing. Kept for v1 compatibility. Drop it on the next breaking bump.
- `"desc:"` with an empty prefix matches every monitor, so a typo silently picks the leftmost one.

**Why:** roles fix the manual-sharing flaw (029), and they survive cable swaps via `desc:`. Later features (stats, popups) place themselves by role.

**Open:**
- A configured `main` that matches nothing → null, with no fallback to the largest. Revisit when something reads `main`.
- Your DP-2 and DP-3 are the same model (AOC CQ27G4). Only the serial tells them apart: DP-3 = `desc:AOC CQ27G4 1O0Q5JA008352`.

**Result (2026-10-23):** manual `mode sharing on` shows the strip (029 flaw fixed), and real shares work as before. You don't need the manual strip but it's fine to keep.

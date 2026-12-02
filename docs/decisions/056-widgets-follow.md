# 056 Desktop widgets move to where they are seen
Status: done · Source: you + inferred

**Decision:** A desktop widget (weather 043, media 042) whose spot is covered moves to a spot where it can be seen (you: "move/appear there instead"). Answers from 2026-11-19.

**Config, per widget** (`[weather.widget]`, `[media.widget]`):
- `follow = "covered"` (default, inferred) | `"busy"` | `"off"`. You wanted both tried and configurable:
  - `covered`: any window overlapping the widget's area on that monitor's current workspace (tiled, floating or fullscreen).
  - `busy`: any window at all on that monitor's current workspace.
  - `off`: today's behaviour, it stays put.
- `follow_monitors = []`: the monitors to try, in order. Empty: the widget's own monitor first, then the others from left to right.

**Where it goes (you):** its own spot if free; else the same spot (`position`) on the next free monitor in the list; if that spot is taken everywhere, the other corners, monitor by monitor in the same order. A spot is also taken by another widget already placed there. **None free (you):** it stays on its home monitor (changed by 063: it stays where it last was).

**Motion (you):** it moves only after the windows have settled (250 ms without changes, so dragging a window doesn't make it jump; you asked for quicker than the first 500 ms), then slides out at the old place and in at the new one. No fade.

**How (inferred):** placement is a shell data module (`modules/placement`, one place for every widget) using Quickshell's Hyprland window list (position, size, workspace; no titles). The config arrives with each widget's state as today.

**Flaws:**
- **A widget can wander away** to a monitor you don't look at; `follow_monitors` limits where.
- **`busy` moves it** even when nothing covers it.
- **Special workspaces** (scratchpads) count as covering their monitor while open (inferred).

**Built:** `[weather.widget]` and `[media.widget]` `follow` (`covered` default, `busy`, `off`; unknown = config error) and `follow_monitors` (role, port or `desc:`, like `monitor`; empty or `"desc:"` entries are an error). Published with each widget: `follow`, `follow_monitors` as configured, and `follow_targets` (inferred, additive): the connected monitors they resolve to, in order (empty until roles are known). Shared in core: `Follow`, `Roles::select_ordered`, `check_follow_monitors`. Shell: `modules/placement` (Placement singleton + pure `placement.js`). A design puts in one request per widget instance (`<group>:<home monitor>`: spot, card size, margin `Look.widgetEdge`, follow, candidates) and reads `Placement.at(group, screen)`. Area = the card at its spot inside the monitor minus Hyprland's `reserved` (the bar), plus the margin on every side; a window counts when it overlaps that area on the monitor's active workspace (`lastIpcObject` at/size/workspace only; hidden or unmapped windows skipped). Order (inferred): widgets whose own spot is free (or `off`) claim it first, then the movers by id; one instance per group per monitor (one window per screen per widget). Other corners nearest first: across, up/down, diagonal (center: all four). Hyprland (0.57) sends no event for a window drag or resize or a tiled layout change by key, so Placement (146) refreshes `refreshToplevels`/`refreshMonitors` 100 ms after a window, focus, workspace, special or monitor event and polls every 100 ms for 500 ms after it; at rest it polls every 2 s only while a shown workspace has windows (none on an empty desk); a change seen polls every 100 ms until it settles; it commits 250 ms after the last change. A drag with no event is seen within ~2 s. A new or changed request (widget appears, config) commits at once. Design: `DesktopWidget` (one window per screen as before; Media/WeatherWidget are thin wrappers). The slide happens inside the mapped window: out toward the nearest side edge (center: down) with SmallAnim (200 ms), then in with LargeAnim (600 ms, no overshoot so the card isn't clipped); the arriving window maps with the card out of sight and waits 200 ms. Windows map/unmap only while the card is out, so Hyprland's layer fade shows nothing; a widget that appears or hides (player, mode view) does so at once, as before. `SPECTRA_PLACEMENT_DEBUG=1` logs placements (ids, monitors, spots). Test: `nix develop -c tools/placement-test/run.sh` (qs off-screen; 21 cases).

**Open:**
- none.

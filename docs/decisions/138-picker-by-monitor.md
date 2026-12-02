# 138 Share picker: Workspaces grouped by monitor
Status: done (merged 2026-11-27, spectra 0.3.0) · Source: you (2026-11-25: "could group the workspaces more by display"; gaps Later, 123; 2026-11-27: "SPM2") + inferred (the variants, the edge cases below)

**Decision:** the share picker's Workspaces section (SP1, 123) shows a column per monitor instead of one flat grid: **SPM2**. Look: mockup `docs/designs/mockups/SharePickerMonitors.dc.html` (SPM1–SPM4).

**Why:** the flat grid listed workspaces in xdph's order with "DP-1 · 2 windows" under each card; with three monitors and several workspaces each you had to read the small print. The columns read like the desk, the same picture as the Screens map.

## Variants
- **SPM2 desk columns (picked, built):** one column per monitor, widths in proportion to the monitors, workspaces stacked down each with thumbnails in the monitor's shape; the focused monitor's header and rail in primary; special workspaces in a row below. ← → between monitors, ↑ ↓ within one.
- SPM1 a section per monitor (was the recommendation), SPM3 a chip per monitor over a one-monitor grid, SPM4 the flat grid with monitor badges: mockup only, not in code.

## Built (2026-11-27, branch picker-monitors)
- **Order:** columns by the monitor's x only (`XDPH_OUTPUT_SHARING_LIST`); y is ignored, so an offset monitor keeps its place in the row (inferred).
- **Width:** in proportion to the logical width, at least 160 px a column (`minColumn`); a portrait monitor gets its own narrow width and tall thumbnails in its shape.
- **Many monitors:** when even 160 px each doesn't fit the 760 px sheet (five or more), the row **scrolls sideways** rather than wrapping (inferred: wrapping would break the left-to-right desk picture); Shift + wheel, a touchpad swipe, and the arrow keys bring the chosen column into view.
- **Busy monitor:** every column is as tall as the tallest one's cards, at most 400 px (`maxBody`); a longer column scrolls by itself (StyledFlickable, the shell's scroll rule) and keeps the chosen card in view.
- **Special workspaces** (`special:*`) get their own row below the columns, titled "Special"; a workspace on a monitor xdph didn't list joins that row, which is then titled "Other".
- **A workspace's monitor:** Hyprland's (`HyprlandWorkspace.monitor`), else its windows' monitor, else xdph's output when it names exactly one.
- **Keys:** ↑ ↓ in a column (↓ from the last goes to the row below), ← → to the nearest column with workspaces at the same row (or its last); in the row below ← → along it, ↑ back to a column. It starts on the workspace shown on the focused monitor and follows it until a key or click picks one (Hyprland's data may come in after the sheet).
- Cards no longer repeat the monitor: "on screen · 2 windows", "hidden · 1 window", "empty".
- Code: `shell/modules/sharepicker/columns.js` (pure, 40 tests in `tools/share-picker-test`), `WorkspaceColumns`/`WorkspaceColumn` in `shell/designs/minimal/sharepicker/`, `Picker.workspaces[].monitor`. Gallery page `SharePickerMonitors` (your desk with a busy DP-1, the last one chosen, five monitors with a portrait and an offset one scrolled sideways, "Other").

## Addendum: Windows tab too (you, 2026-11-27: "workspace group by monitor is fine, but I'm thinking the same thing would be nice for windows too")
Status: built (branch picker-windows), awaiting your live test.
- The Windows tab uses the same SPM2 columns: one per monitor, same widths, 160 px minimum, sideways scroll at 5+, a busy column scrolls past 400 px, same keys; today's window cards (app icon, title, "class · workspace N") stacked, thumbnails in the monitor's shape. Windows on a special workspace sit in the row below ("Special"), those on no known monitor too ("Other").
- A window's monitor: its workspace's (Hyprland), else the window's own, else the monitor its IPC info names by id. xdph's window list carries no output, so a window Hyprland doesn't know goes to "Other" (inferred). Titles stay as before: only the picker's own qs process (009); the grouping uses addresses and monitors only.
- It starts on the first window of the workspace shown on the focused monitor; typing to filter keeps the columns (a column with no match says "No match here") and goes back to that start.
- One component for both tabs: `SourceColumns`/`SourceColumn` (were `WorkspaceColumns`/`WorkspaceColumn`), `columns.js` takes any items with a `monitor` (and `special` for windows); 13 more tests. Gallery page `SharePickerWindows`.
- The footer hint now reads "← → ↑ ↓ move".
- Flaws: a window's thumbnail is drawn in its monitor's shape, not the window's (a tall terminal looks squashed; same card heights in a column). The tab is now as tall as the busiest monitor's column (up to 400 px) plus the row below, taller than the old 2-row grid.

**Flaws:**
- Height follows the busiest monitor up to 400 px: a busy column next to short ones leaves empty space under them, and the sheet is taller than the old grid (~890 px with a Special row on your desk).
- At 160 px a 3440 × 1440 thumbnail is only ~60 px high (five or more monitors).
- A column's own scroll and the row's sideways scroll nest; a plain wheel always scrolls the column, sideways needs Shift (or a swipe).
- Special workspaces shown on a monitor right now still sit in the row below, not under that monitor.
- The key hints in the footer said only "← → move" (fixed in the addendum).
- Not checked live with real thumbnails (gallery stand-in tiles only); the hand run in a nested Hyprland is still to do.

**Open:**
- Your live test.
- Hide empty workspaces (xdph lists them; rarely what you share)? Inferred default: show them.
- The Windows section grouped by monitor the same way: built (addendum).

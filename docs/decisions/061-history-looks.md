# 061 Notification history: three looks, do not disturb
Status: done · Source: you + inferred

**Decision:** The history panel (027, 034) gets the three looks from the mockups (canvas "More" page, `docs/designs/mockups/History.dc.html`; you: "apply notification history redesign you mocked before"; earlier you liked all three and picked H1 in 048).

**Look:** `[notifications.history] look = "grouped"` (default, H1) | `"timeline"` (H2) | `"filters"` (H3).
- `grouped`: one group per app, with Do not disturb and Clear all at the top. **Each group starts with a header row (you: "grouping root beeing a notification then makes no sense")**: the app's icon (desktop file) and name and the count, then its notifications under it (the newest few, the rest behind "show more"; collapse/expand per group).
  - **Websites split (you: "one group for protonmail and one for other website"):** for browsers (apps whose desktop file has Category `WebBrowser`, plus `[notifications.history] split_by_image = [desktop ids]`, minus `no_split = [...]`), notifications are grouped by their image too: a browser passes the website's icon as the image, and spectra stores images under a content hash, so one site = one image = one group. The header shows that site icon with the browser's name small ("Zen"); the site's own name isn't sent by the browser (Zen sends no origin). Chat apps are not split (their image is the sender's avatar).
- `timeline`: newest first under Today / Yesterday / Older, compact rows (icon, title, one line of body, time), a search field on top (title, body, app; inferred: also typing anywhere focuses it).
- `filters`: a chip per app with its count ("All" first) to filter; critical notifications stay pinned on top until dismissed.
- **Critical** entries use the critical card style the popups use (N7a/N7b, 048) in every look.
- **Kept:** actions, Enter/click runs the default action and the entry leaves history, delete per entry, Clear all, keyboard use (034).

**Placement (inferred, as the other panels since 051/054/060):** a drawer joined to the right screen edge, curving into the screen at top and bottom, sliding in and out; window always mapped (no Hyprland fade). `[notifications.history] place = "drawer"` (default) | `"float"` (today's card off the edge).

**Do not disturb (new, the H1 button):** `spectra dnd on|off|toggle`, the panel button, and published state (`notifications.dnd`, additive). While on: popups are not shown, but every notification is still stored in history; critical ones still pop up (inferred, as Caelestia). Survives restarts (state file). Game mode (020) does not switch it yet.

**Flaws:**
- **`grouped` hides older entries** of an app until expanded.
- **DND has no indicator in the bar** yet (only the panel button and `spectra dnd`).

**Open:**
- none.

**Built (2026-11-20, rulings while building, inferred):**
- Rust: `[notifications.history] look`, `place`, `split_by_image`, `no_split` (published in `state.notifications`); DND in `dnd.json` next to the history, `spectra dnd [on|off|toggle]`, client message `dnd`. Turning DND on also takes the showing non-critical popups away (they stay in history); one that was never stored (transient, `popup_only`) gets "expired". DND switches even while the notification server is off.
- Grouped: groups start open and show the newest 3, then "Show N more" / "Show less". A critical entry stays in its app's group, drawn as the critical card. Keys: Enter or Space on a header or "show more" opens/closes it, Left/Right close/open, Left on an entry closes its group; Delete on a header deletes the whole group. The header's icon comes from the desktop file (heuristic lookup of the desktop-entry hint, else the app name); without one, the app's initial.
- Timeline: times are clock times (date when older than two days); Esc clears a search before it closes the panel.
- Filters: Left/Right switch the chip; critical entries stay pinned under every filter.
- Every look: a critical card's close button deletes it; DND and Clear all are small icon buttons beside the search (H2) and the chips (H3).
- `StatsDrawer` became the shared `SideDrawer` (stats and history). The drawer window takes the keyboard only while open.
- Not done: a mouse way to delete a normal entry (keyboard Delete only, as before).

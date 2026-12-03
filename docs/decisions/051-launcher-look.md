# 051 Launcher: Caelestia look, where it opens
Status: done (`bar` joins the top edge, 154) · Source: you + inferred

**Decision:** The minimal design's launcher (035, 048 L1) follows Caelestia's (you: "i really like how caelestias launcher is … more or less use their one"), with a choice of look and of where it opens (you: "i want all", picked on the canvas's Launcher page, 2026-11-19).

**Look:** `[launcher] look = "tint"` (default, LS1) | `"filled"` (LS2). Replaces 048's `launcher.look` (L1–L4).
- **Rows:** 56 px, 36 px app icon, the name (title role), the description muted below (comment, else generic name), elided on one line. A heart on favourites (inferred: `[launcher] favourites = ["firefox", …]`, app ids).
- **Selection:** `tint`: a light onSurface tint that slides between rows. `filled`: the selected row is a filled pill (secondary container) that slides the same way.
- **List:** at most 8 rows, the box fits its rows. Rows fade and move as you type (Caelestia's list transitions). The selection follows the keys and scrolls the list to keep it in view.
- **No results:** a large symbol, "No results", a muted hint.

**Placement:** `[launcher] position = "bottom"` (default, LP1) | `"top"` (LP2) | `"center"` (LP3) | `"bar"` (LP4) | `"corner"` (LP5).
- `bottom`, `top`: a drawer joined to that screen edge with curved inward corners, centred, sliding in from the edge.
- `center`: a floating card a quarter down, centred (today's place).
- `bar`: grows out of the bar like the tray popout (050), at the bar's top, on the bar's side.
- `corner`: joined to the bar and the bottom edge, like a start menu.
- **Search field:** nearest the edge it is joined to: at the bottom for `bottom` and `corner`, on top otherwise. The best match is always the top row, as in Caelestia (you, acceptance: best match at the bottom was "kinda fucked up").
- On the focused monitor, as today (035). A floating bar (outlined style) makes the drawers float with the bar's gap, like 050.

**Bug fixed with this (035):** Quickshell rescans the installed apps every few seconds and rebuilds its list one entry at a time (apps installed twice flip). The launcher no longer resets its selection or rebuilds its rows on that.
- **Ranking (acceptance fix):** plain matches before fuzzy ones: the name starts with the search, then a word in it does, then it contains it; names that only have the letters in order come last. Then fuzzy score, launch count, length, name.

**Flaws:**
- **`bottom` and `corner` cover the bottom of the screen,** where a media widget or notifications may sit. The launcher is an overlay, so it sits above them while open.
- **`bar` shares the bar's popout space** with the tray popout: opening the launcher closes a tray popout.
- **8 rows of 56 px are tall** (about 560 px with the field). On a small screen the list shows fewer rows (it never passes the screen).
- **No bar launcher button yet:** `bar` opens by the shortcut only. A bar button entry is later.

**Open:**
- none.


**Built (inferred rulings):**
- Config `[launcher] look`, `position`, `favourites` (exact desktop ids, no patterns); unknown values are config errors. They reach the shell in the `launcher` reply (additive, protocol v1).
- **No wrong-place flash:** the reply comes only when the launcher opens, so after a (re)connect the launcher waits for the first reply before it shows (at most 300 ms, then the defaults).
- **Window:** one full-screen overlay that ignores reserved space and leaves the bar's width itself (`bar` and `corner` join the bar even with other reserved space around). Only the box takes input (mask); a click elsewhere closes (Hyprland focus grab), as the pinned tray popout.
- **Drawers:** joined with fillets of `radiusNormal`, outer corners `radiusLarge` (rows one step inside, as LS1). Bar surface colour. Flush drawers grow out of the edge with the content sliding along (DefaultSpatial open, StandardSmall close); the box follows the row count with the same motion. `center` fades and scales in. With no bar on the screen, `bar` and `corner` join the screen edge on the bar's side.
- **`bar`:** reuses the tray popout's body (BarPopoutBody, now with width range and corner radius), at the bar's top. Opening the launcher at `bar` or `corner` closes a tray popout on that screen.
- **Keys:** Down, Tab, Ctrl+J/N go to the next result; Up, Shift+Tab, Ctrl+K/P back. On key repeat the selection jumps instead of sliding, to keep up.
- **Rows:** the description is the comment, else the generic name; an app without an icon shows a quiet symbol. The launcher field has no focus ring (Field `ring: false`), as LS1.
- **Rows that fit:** at most 8; fewer when the screen (less the fillets; `center`: less its quarter-down start) has no room.
- The motion and list transitions follow Caelestia's launcher (GPL-3.0, credited in LauncherPanelContent).

**Later:** Caelestia's extras: `>` commands, calculator, colour scheme and wallpaper switching in the launcher (035 put commands in a later milestone). Each gets its own decision.

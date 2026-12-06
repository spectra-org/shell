# 162 Calendar: the agenda's rows (widget and dock)
Status: accepted (you, 2026-12-06: "AR1"): AR1, built on the calendar's `agenda-end-fix` · Source: you (2026-12-06: "the calendar looks off after updating. it has a weird agenda design we didnt decide on and has the cut off as bad or even worse on bottom") + inferred (the variants, the recommendation)

Follows 161: its round 1 "shared fixes" replaced the pills with flat rows (time column, 3 px bar, title, marks at the far right, a red now line) without a pick. Mockup `docs/designs/mockups/CalendarAgendaRows.dc.html`, at your dock size (553 wide, the calendar section 540 × 640, the weather under it), one made-up week, each variant ending in WA2's end.

**The cut-off (a bug, not a choice):** in the dock the list's fade went into the card colour, which the dock sets transparent: no fade, a hard cut. Fixed on `agenda-end-fix` (calendar: the card's `base`, the lists fade into it, a top fade once scrolled; shell: the dock passes its section colour). WA2 stays as picked.

**The variants (inferred):**
- **AR1 pills** (v0.3.3 as built): a pill per event, dot, time, title, "all day" and marks at the right end; past events fold into "1 earlier"; no now line.
- **AR2 flat rows, cleaned up** (recommended): today's rows with the marks right after the title, only "in 1 h 35" at the right edge, a hatched bar for busy placeholders; "1 done ⌄" in today's heading, no lone now line (the next event's time is primary; the line only between unfolded done rows and the next).
- **AR3 day blocks:** the day of the month big on the left (today in a primary circle), the day's events beside it as one-line entries, hairlines between days; "✓ 1 done" as today's first line.
- **AR4 two-line rows:** title and marks, then "13:00 – 14:30 · Personal" (as the window's agenda, AA1); the next event a 22 % tinted block with "in 1 h 35", which is the now marker.

**Pick (you, 2026-12-06: "AR1"):** AR1, the v0.3.3 pills in the widget's and dock's agenda (`CalendarPillRow`, the v0.3.3 row), with the WA2 end (fades into the colour under the list, thumb, "Nothing after"). The window's agenda (AA1), the day list under the month and the days view keep the flat rows. In the dock's `cards` the pills take one surface step up (v0.3.3 drew them in the card's own colour, invisible).

**Recommendation (inferred, before the pick):** AR2: as dense as today, fixes the two things that look off (marks far from the title, the now line alone under "Today") and is the smallest change. AR3 if the list should read less like a table.

**Flaws:**
- AR2 stays a plain list; a long title still pushes its marks to the right.
- AR3 drops the words "Tomorrow"/"Tuesday" to caps and is a third agenda look beside the window's.
- AR4 shows about a third fewer events in 640 px.
- AR1 is busy over the weather's tiles (pills on pills).
- Static mockups: only the filled style in the dark scheme; the hatched busy bar is not checked in light or wallpaper schemes.

**Open:**
- Whether the day list under the month (WM1) and the days view take the pills too (they keep the flat rows for now).
- Whether the window's agenda (AA1) moves to the same row (it keeps its flat two-line rows).
- The sharing (busy) look of each variant, and S (340 wide): not drawn.

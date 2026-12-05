# 161 Calendar: redesign of the widget, the docked calendar and the window
Status: done (calendar v0.4.0, shell v0.9.0; you, 2026-12-04: "WW2 WM1 WA2 AM1 drop the year AA1 AD1"; round 1: "CA1 is kidna nice idea"): CA1, WW2, WM1, WA2, AM1, AA1, AD1; Year dropped (parked) · Source: you (2026-12-04: "calendar widget dock thing and app needs redesign"; it does not match Spectra (spacing, type, shapes, colours), it is too cramped and cluttered, the layout and structure are wrong (header, sidebar, details pane, views); "no caelestia as reference, they had it not good too and overall dont have this feat at all properly. so its our concern. mix of polish and rethink") + inferred (marked)

Revisits 067 (the widget), 087 (Agenda default), 103 (the window: CW1 sidebar, CE1 side pane). Mockups `docs/designs/mockups/CalendarRedesignWidget.dc.html`, `CalendarRedesignDock.dc.html`, `CalendarRedesignApp.dc.html` (static HTML, today's flaws listed on each). The labels CW/CD/CA here are this round's; 067's CW5–CW7 and 103's CW1–CW3 are other things.

**Not Caelestia (you):** for the calendar, Caelestia is not the reference (the project default elsewhere, AGENTS.md): it has no proper calendar. The family to match is Spectra's own: the music app and Files (cards on surfaceContainer, 12 px gaps, Look.qml's scale), the weather and media widgets (caps caption headers, tiles).

**Shared by every variant (inferred, recommended):**
- Events: the calendar colour at 22 % over surface with a 3 px edge in the full colour, text always onSurface; the past is the whole block at 50 % (readable); the selection a 2 px primary ring. Replaces saturated blocks with dark text and the muddy, unreadable past.
- Agenda rows flat (no pill per row): time column 40, colour bar 3, title 13; the selection a primaryContainer row.
- One control size per piece: widget and dock 32, the window 40. Sync state only when something is wrong (a chip), no footer.
- The window's week fits 08–22 into the height (no grid opened at 10:00 with blocks cut at the top).

**The variants:**
- **Widget (floating card, M 540 × 600, S 340):** CW1 polish (one header row, icon switch, ⋯ menu, flat rows); **CW2 next first** (a Next tile, a 7-day strip, the day's events; no view switch; recommended); CW3 split (mini month beside the day list, today's MO3 made the only layout); CW4 timeline (today as a horizontal track, the coming days as chip lines).
- **Dock ("the dock thing": the calendar section of the widget dock, `place = "dock"`, `dock = "panel"`; the same `CalendarWidgetContent` as the card today):** CD1 polish (the weather's header line, icon switch, flat rows); **CD2 tiles** (a Next tile and two count tiles, then rows; the weather tiles' grammar; recommended); CD3 strip (7-day strip and the chosen day); CD4 glance week (a mini grid of untitled blocks, the selected one spelt out).
- **Window, each at 1440 × 900 and 896 × 760, closed and with the details open:** CA1 polish (103's layout in three cards, one tidy header row; under 1100 the sidebar folds, the switch becomes "Week ▾", the details float as a sheet away from the event); **CA2 views in the sidebar** (like music: Day…Year and Search as sidebar rows with keys, mini month, calendars; the header only title, ‹ Today ›, New; under 1100 a 64 px rail, and with the details open the grid shows the three days around the selection; recommended); CA3 day column (mini month and the day's list on the left, the event opens inside the list, no details pane; under 1100 four days); CA4 popover (no side panels, one header with a search-and-add field, details in a popover beside the event).

**Recommendation (inferred, round 1):** CW2, CD2, CA2; you kept CA1 instead. **Round 2 (inferred):** WW2, WM3, WA3, AM1, AY2, AA1, AD1. They share one idea (what's next first, navigation out of crowded headers) and fix the narrow header by structure rather than by dropping pieces (the `narrow-title` stopgap on the calendar repo stays until then).

**Also proposed (inferred):** a docked calendar takes the dock's width (360 by default); `size` only applies to the floating card. Today a docked calendar without `size` is M, so the whole dock becomes 540 wide (`WidgetDockBody.sectionWidth`).

**Round 2 (you, 2026-12-04):** "no you kinda miss the redesign i need. CA1 is kidna nice idea. but i need more work on the things that are bad. widget: week view looks bad/cramped, month is ugly, agenda bottom snapoff thing is ugly. app month and year are ugly, agenda is kinda stupid so wide same goes for single day." So the window keeps **CA1** (today's layout in cards: sidebar, main card, one header row) as its frame (you), and the work moves to the views themselves, one board each (`docs/designs/mockups/CalendarRedesign2*.dc.html`, today's render and its flaws first):
- **Widget week** (cramped): WW1 fit the whole day (seven columns, wrapped titles), **WW2 fewer days, readable** (four at M, three at S, a real grid; recommended), WW3 the week as rows of chips, WW4 a glance grid of untitled blocks + the chosen day.
- **Widget month** (ugly): WM1 calm dots, WM2 heat tiles, **WM3 lines and spans** (cells, two colour lines per day, a multi-day event one line; recommended), WM4 titles in the month at M.
- **Widget agenda end** (the "snapoff": as built the list is clipped by the card, a heading or half a row left at the edge above the footer): WA1 whole rows then "+ 5 more", WA2 a soft fade with a scroll thumb, **WA3 near, then later** (today and tomorrow in full, then one-line entries that always end whole; recommended), WA4 the card's height follows the list.
- **App month** (ugly): **AM1 a real grid** (hairline cells, numbers top-left, timed events as text lines with times, all-day and spans as tinted bars, "+ more"; recommended), AM2 month + the week's list, AM3 the chosen week opens, AM4 day shapes (a 08–22 strip per cell).
- **App year** (ugly): AY1 heat for every month with counts, **AY2 linear year** (a row per month, days in columns, trips and conferences as named bars; recommended), AY3 months with their highlights listed.
- **App agenda** (too wide): **AA1 a 520 px column + the week grid and today's free time beside it** (recommended), AA2 days as cards in columns, AA3 a table (time, length, event, calendar, place, who), AA4 each row with a 08–22 track.
- **App day** (too wide): **AD1 a 560 px day column + next event, free time, tomorrow beside it** (recommended), AD2 today with narrow neighbours, AD3 the day across (hours left to right, cards with notes under it), AD4 rich blocks in columns.
- Round 1's other variants (CW, CD, CA2–CA4) stay on their boards as options, not picked.

**Picks (you, 2026-12-04: "WW2 WM1 WA2 AM1 drop the year AA1 AD1"; round 1: "CA1 is kidna nice idea"):**
- **Window frame CA1:** three cards (sidebar 260, main, details 320); the header one row in the main card: ‹ Today › as one 40 px pill, the title, the view switch, search. Day and Week fit 08–22 into the height (the rest scrolls). The sidebar stays while details are open. Under 1100 px: the sidebar folds behind a menu button, the switch becomes "Week ▾", the details float as a sheet over the side of the grid away from the event. Supersedes the calendar repo's `narrow-title` stopgap.
- **Shared fixes (all pieces):** tinted event blocks (22 %) with a 3 px edge, onSurface text, the past at 50 %, a 2 px primary ring for the selection; flat agenda rows; one control size per piece (widget 32, app 40); sync state only when something is wrong (a header chip), no footer.
- **Widget:** one header row (CW1: title, ‹ › in Week and Month, the switch as three icons, a ⋯ menu); **WW2** as many days as fit at ~110 px (four at M from yesterday, three at S from today), ‹ › a day, the app keeps Mon–Sun; **WM1** calm dots (one per calendar, at most three), the shown week a band, the past dimmed; **WA2** the agenda scrolls and ends in a 48 px fade with a 3 px thumb while there is more, "Nothing after <date>" at the end.
- **App views:** **AM1** a real grid (hairline cells, timed events as lines, all-day and spans as tinted bars, "+N more" opens the day; times drop first when narrow); **AA1** a 520 px list with the week grid, today's free stretches and what is coming beside it (the side goes under 1000 px); **AD1** a 560 px day column with the next event, free stretches, tomorrow and what is done beside it (narrow: a strip of chips over the grid; an open event's details replace the side).
- **Year dropped (parked, 126):** the view, its key `y`, `[calendar.window] view = "year"` (still read: it opens Week), its gallery page and docs go; the mockups (`CalendarRedesign2AppYear`, AY1–AY3) and this row stay.
- Not picked: the dock looks (CD1–CD4), CW2–CW4, CA2–CA4 and the other round 2 variants (they stay on their boards).

**Why:** the owner's list: off-family look, cramped, wrong structure. Today's pieces stack two rows of controls before any event (widget, dock), every row is a pill, colours either shout or become unreadable, and the window's header holds six control shapes that do not fit under ~1100 px.

**Flaws:**
- CW2/CD2 drop Week and Month from the small pieces (they live in the app and the grown L card); someone who used the docked week loses it.
- CA2 moves view switching to the left edge (further for the pointer; keys D/W/M/A/Y unchanged); the 896 rail hides the mini month.
- Fewer days with the details open (CA2, CA3) changes what Week shows depending on the window width.
- Static mockups only: the 50 % past and the 22 % tint are not checked against the other styles (outlined, flat) or the light and wallpaper schemes.
- A dock look separate from the card look is one more config key (`[calendar.widget] dock_look`).

**Open:**
- Round 2: one pick per view (WW, WM, WA, AM, AY, AA, AD); whether the widget's Week means "days around today" (WW2) while the app's stays Mon–Sun.
- The new layouts at 896 with the details pane open (round 2 draws the views closed).
- Which variant per piece; whether CA1's narrow sheet or CA2's fewer days is the rule for the details under 1100 (they can be mixed).
- Whether the L card (the grown widget) follows the chosen window layout.
- Editor (CE1) in CA3's list and CA4's popover: a sheet then, not drawn yet.
- While sharing (busy blocks, 067 P1) and the empty day ("Nothing until Sat 09:00") for CW2/CD2: not drawn.
- Gallery pages for the picked variants (126) when built.

# 068 Desktop widgets can dock: part of the frame, by choice
Status: done (cards from both corners or nearly full: a panel, 154) · Source: you (2026-11-20) + inferred

**Decision:** A desktop widget (calendar 067, weather 043, media 042) can float on the desktop as today or be **docked**: joined to a screen edge as one shape in the bar's surface colour, with the bar's fillets, reserving its space so tiled windows make room (you: "be an obstruction, part of the rest of the framework like the game overview is, but as a choice"). Mockup: `docs/designs/mockups/DockedWidgets.dc.html`, picks DK1 (default) and DK2 (option).

**Config, per widget** (`[calendar.widget]`, `[weather.widget]`, `[media.widget]`):
- `place = "float"` (default: today, follow 056/063) | `"dock"`.
- `dock = "panel"` (default, DK1: full height along the edge, fillets at top and bottom, like the game panel 060) | `"card"` (DK2: only as tall as its content, joined to the edge and the screen top or bottom). **Flaw (DK2):** Wayland reserves a whole edge strip, so the space under the card is reserved but empty.
- The edge comes from `position` (a right corner: the right edge; a left corner: the left edge). Docked widgets never move (no follow): they are never covered.

**One dock per edge (you: "if weather and player have space there too and/or I allow it it should also be part of the dock"):**
- All widgets docked on the same edge of the same monitor share one column and one surface (DK3's idea), divided by gaps; a section with nothing to show (no player) folds away.
- Order top to bottom: by `position` (top corners first), then calendar, weather, media (inferred).
- **Room (inferred):** if they don't all fit the height, the ones that don't fit float instead (with a log line), in reverse order; `dock_order` can be set later if needed.

**On the bar's side (you: "positioning makes it merge with the bar if it happens to be on the same side"):** a dock on the bar's edge joins the bar: one shape, the bar widening into the dock's column, with the bar's own fillets moving to the dock's outer corners. The reserved width is the bar plus the dock. The outlined (floating) bar style docks beside the floating bar with the same gap instead (inferred).

**Game mode (inferred, proposal on the board):** on the edge of game mode's stats panel (060), the dock slides out and the stats panel slides in, so a game doesn't lose both widths; reversed when game mode ends. `[gaming] dock = "replace"` (default) | `"stack"`.

**Flaws:**
- **A dock costs screen width permanently** (that's the point; `place = "float"` stays the default).
- **The card (DK2) wastes the strip under it** (see above).
- **Merging with the bar** changes the bar's shape on that monitor; per-monitor bars (036) and corners (055) must follow.

**Agenda fills the dock (you, 2026-11-20: "agenda should take up as much space as available vertical"):** in a dock panel (DK1) the calendar in the agenda view (size S, or `view = "agenda"`) takes all the height the other sections leave; `[calendar.widget] height` still caps it when set. ~~A month or week view keeps its own height~~ (replaced, you, 2026-11-20: "give more room to the vert month thing and week thing"): every view fills, see the round 4 note below.

**Later (you: "just a fun idea, not now"):** a combined weather + calendar section (e.g. the day's forecast inside the agenda).

**Open:** none.

**Built (branch `dock`):**
- Config: `place`, `dock` on the three widget sections (core `Place`, `DockLook`, `check_place`: `place = "dock"` with `position = "center"` is a config error, inferred); `[gaming] dock` (`GamingDock`), published as `state.gaming` by the gaming module. Protocol fields additive.
- Data: `shell/modules/dock/Dock.qml` (columns per screen edge, overflow, which bar fillets a dock takes over). A docked widget's floating window stays away (`Dock.holds`), so follow (056) never sees it.
- Look: `WidgetDockBody.qml` (shape, sections, slide; the sections are the floating widgets' own `*WidgetContent`, on the dock's surface: no fill, shadow, border, radius) and `WidgetDock.qml` (the window). Inferred: in a panel, sections from bottom corners sit at the panel's bottom; a card joins the top if its first section is at a top corner; the column is as wide as its widest section (calendar by size, weather/media `size`); a hairline in a gap between sections.
- **Bar merge (inferred, the cleanest found):** the dock window ignores other layers' reserved space and sits at a margin of the bar's width, its surface reaching `Look.dockOverlap` (2 px) back under the bar, so the two windows read as one shape with no seam even at fractional scales. A separate 1 px window reserves the dock's width (reserved space adds up per edge: bar + dock), so the dock never jumps when the bar or the game panel reserve theirs. The bar hides the fillets the dock covers (`BarContent.dockJoin`); the dock draws them at its outer corners, square when the bar's corners are "square". Outlined: one gap beside the floating bar.
- Game mode: "replace" gives the zone back at the start of the slide out (windows re-tile once); "stack" moves the dock beside the stats panel.
- Docked calendar: no expanding (a click on the card does nothing); its popover works (keyboard and focus grab while open).

**Flaws found while building:** the bar popout (050) opens over a dock on the bar's edge; with "stack" the stats panel's fillets reach into the dock; a widget floating on another monitor may follow onto the monitor where the same widget is docked; a dock panel leaves the calendar at its configured size (no taller layout for the full height yet).

**Separation inside one dock (you, 2026-11-20, mockup `DockSections.dc.html`: "don't like how SEP3 makes it lighter bg but I like how clean that looks, SEP1 is fine, rest is not"):** `[dock] separate = "spaced"` (default: SEP3's layout, each section with the same inner padding and even gaps, but on the dock's own surface, no lighter card, and SEP1's hairline centred in each gap) | `"hairline"` (SEP1, a full-width line in the gap) | `"cards"` (SEP3 as drawn, a lighter inner card per section; kept as an option). SEP2, SEP4, SEP5, SEP6 not taken.

**Built (agenda fill and separation, 2026-11-20; inferred rulings, overrule any):**
- **Config:** `[dock] separate = "spaced"` (default) | `"hairline"` | `"cards"` in the daemon's config (too small for a crate, like `[compat]`); published as `state.dock` (`{separate}`), protocol additive.
- **Spaced/cards:** a frame of `Look.dockFrame` (the spacing: 12 px, flat 8) round the sections and the same gap between two. **The dock is the frame wider** than its widest widget (inferred: the widgets keep their floating width, so e.g. weather's six hours don't wrap); the reserved width grows by 2 frames. Cards: `surfaceColor("high")`, `Look.dockCardRadius`. **Hairline:** as before (no frame, a line in each gap).
- **Spaced draws hairlines too (round 4, you: "you still dont have the separation as default"; look inferred):** the same line as "hairline" (outlineVariant, hairline stroke), centred in each 12 px gap and inset by the frame so it lines up with the sections' edges; also above sections pinned to the panel's bottom (e.g. media), wherever they are. "hairline" (line only where a filling section meets them) and "cards" (no lines) unchanged.
- **Agenda fill:** in a panel, the calendar in the agenda view gets the height the other sections leave (never less than its usual height); `height` set: that height. It counts with its usual height when deciding what fits, so switching views never changes what floats. With a bottom section, a hairline (hairline mode) sits in the gap where they meet. Month and week keep their height.
- **Checked:** gallery `DockSeparate` (spaced, hairline, cards), `DockAgenda` (fill, `height = 400`, week), the older dock pages, all three styles; the placement test; a real shell load with the calendar docked (separate = "cards"). **Not checked:** live with weather (no network allowed in checks), toggling views live in the dock.
- **Flaws:** in "cards" the controls inside a section (switch, tiles, rows) use the same tone as the card, so they lose their outline (SEP3 moved them a tone up; that needs a tone-shift in every widget's content). The dock is 24 px wider than before in spaced and cards.
- **Every view fills (round 4, 2026-11-20; inferred rulings):** in a panel the calendar fills the height the others leave in month, week and agenda alike (`height` still fixes it; it still counts with its usual height for what fits). Month split (MO3): the grid keeps its 34 px weeks, the day list below gets all the extra height (scrolls). Week: the hour grid gets it (48 px/hour kept; an hour before now at the top, unless that would scroll past 24:00, then the day's end is at the bottom). Bars and heat: the six rows grow with the height (bars: more bars per day; not capped). Gallery `DockViews` (month split M and S, week M) and `DockAgenda`. **Flaw:** a tall heat month has very tall cells.

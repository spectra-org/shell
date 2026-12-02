# 060 Game mode panel slides in, flush with the edge
Status: done · Source: you + inferred

**Decision:** The game mode stats panel slides in from the right edge as one shape, with nothing floating separately (you: "make it a slide in animation and make them move together … looks flush and neat").

- **Shape:** one surface joined to the right screen edge, curving into the screen at its top and bottom like the bar (055; same JoinedShape, `Look.barFillet`), in the panel's surface colour.
- **Motion:** it slides out of the edge (Caelestia's motion values, as the launcher drawers, 051) and back in when game mode ends. No fade. Its window stays mapped while the panel is up or animating, so Hyprland's layer fade never plays over it (inferred: as the menus, 050/054).
- **Space:** it reserves its width as today; the change is applied when the slide starts, so windows make room while it slides in, and get it back when it has slid out.
- **Screen corners (055):** the two corner pieces stay in the real screen corners (they ignore reserved space) instead of being pushed inward by the panel; the panel slides over them.

**Built note:** the window stays mapped all the time (empty mask and zone 0 while hidden), so Hyprland's map/unmap fade never plays; the slide is the only motion.

**Flaws:**
- **Windows re-tile with Hyprland's own animation,** which can have a different speed than the slide.

**Open:**
- none.

**Built (2026-11-20):** `StatsDrawer.qml` (shape + slide: JoinedShape with fillets running along the top and bottom edges, body grows out of the right edge, content rides the outer edge), `StatsPanel.qml` (window mapped while wanted or sliding, mask = panel, exclusiveZone set at slide start and 0 at slide end), `StatsPanelContent` given a transparent colour inside it. `ScreenCorner` uses `ExclusionMode.Ignore`. Gallery Stats page shows content, open and mid-slide. Not reused: `EdgeDrawer` (its fillets run along the drawer's own edge, here they run along the screen's top and bottom).

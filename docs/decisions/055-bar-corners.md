# 055 Bar corners rounded into the screen
Status: done · Source: you + inferred

**Decision:** Where a flush bar meets the top and bottom screen edges, the screen side gets a concave curve into the screen, like Caelestia (you: "edges/corners on bar are hard, i want rounded like caelestia into the screen").

- `[bar] corners = "all"` (default; you: "can we have it on the opposite corners too?") | `"round"` (only the bar's two) | `"square"` (today's hard corners, kept as an alternative). Per-monitor overrides as for the other bar keys (036).
- **Shape:** the bar and two fillets of `Look.radiusLarge` (inferred) on its screen side, at the top and the bottom, in the bar's surface colour; drawn with the JoinedShape block (the launcher drawers, 051). On a right bar the fillets are on its left.
- **The opposite corners (`all`):** the two screen corners away from the bar get the same curve: a small piece of `barFillet` in the bar's colour in each, its own layer window (no input, no reserved space). With the outlined style's floating bar they are left out too.
- **Only flush bars:** the outlined style's floating bar is already rounded and ignores it.
- **Input and space:** the fillets take no input (the mask is the bar) and reserve no space (the exclusive zone stays the bar's width).

**Flaws:**
- **The fillets draw over** whatever sits in the screen corners next to the bar (a window with small gaps), as in Caelestia.
- **No frame:** Caelestia also rounds the other screen corners with its border frame (054 Later); this rounds only the bar's two.

**Built:** `[bar] corners` (default `all`; `round` = the bar's two only, per-monitor override, `state.bar.corners`). The window is `Look.barFillet` (min of radiusLarge and half the bar width) wider on the screen side, `exclusiveZone` unchanged, mask = the bar body (only when round). BarContent draws the bar with a JoinedShape (left bar: tr and br "right"; right bar: tl and bl "left") and keeps its own fill clear; popouts and the launcher stay put (they sit after the exclusive zone). Corners `all`: two ScreenCorner layer windows (spectra-screen-corner, barFillet square, empty mask, exclusiveZone 0) on the opposite edge, drawn by ScreenCornerShape; flush and enabled bars only. Gallery: Bar page, left-all, right-all, round and square cases.

**Open:**
- none.

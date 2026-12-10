# 168 Lock screen on small screens
Status: accepted (you rejected LS1–LS5: the full drawer, only smaller); built on lock-small, renders pending your look · Source: you (2026-12-09: "the lock screen is a little much on small screen (the right bar) different design ideas or compacting or whatever?") + inferred (the variants)

**Picked (you, 2026-12-09: "no, i would prefer a full drawer only less big, and not the shit you designed here"):** none of LS1–LS5. The split lock keeps its full drawer with every card and its whole content, only scaled down on small screens (narrower, the compact density's sizes), checked as renders of the real QML at 1536 × 960 and 1366 × 768 before you pick. The LockSmall board stays as the record of what was rejected.

**Decision:** on a small screen (a laptop at 1536 × 960, or 1366 × 768) the split lock's right drawer of cards (093, LK3) takes too much: a look for small screens, picked by `[lock] layout` or automatically by screen size (the `compact_below` of 166).

**Variants (mockup LockSmall):** LS1 the drawer compacted (the 166 density: narrower, smaller type, cards collapse to one line each); LS2 no drawer: chips in a row under the password (the existing `widgets = "chips"`, placed small); LS3 the drawer folds to a slim rail of icons with counts, one card opens on a click or a key; LS4 centred: clock, date, field, and one line of glances under it, nothing at the edge; LS5 the drawer only on demand (hidden; a key or a swipe shows it over the wallpaper). `layout = "auto"`: the split on big screens, the pick on small ones.

**Why:** the split lock was designed at 2560 × 1440; at laptop sizes the drawer is about a third of the screen.

**Flaws:** chips and rails show less (media controls, the next event's details); privacy levels (glance/full) must hold in every variant; a second layout to keep working (126: it needs its gallery page).

**Open:** your picks; whether `auto` follows `[look] compact_below` or its own threshold.

**Built (lock-small):** below `[look] compact_below` (per monitor) or with `density = "compact"` the split lock draws its left group and drawer at 0.85 (drawer ~388 px, every card whole); with the compact density the cards are already a step down and the drawer only narrows. Gallery pages LockLaptop (1536 × 960) and LockLaptopSmall (1366 × 768). Inferred: a uniform scale, not the density's own sizes, because Look's density is one for all screens and the lock needs it per monitor.

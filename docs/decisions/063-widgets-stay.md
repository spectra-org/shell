# 063 Desktop widgets: none free, stay where they are
Status: done · Source: you ("shouldn't return to where they belong when there is nowhere space but rather stay where they last are until there is space again anywhere")

**Decision:** Changes 056's "none free: it stays on its home monitor". When no spot is free anywhere, a moved widget stays at its last place (monitor and spot) instead of sliding home. As soon as any spot is free again, 056's order applies as before: home first, then the same spot on the next monitors, then the other corners.

**Inferred:**
- At start (no last place yet) or when its last monitor is gone, "none free" still means home.
- If its last spot was meanwhile taken by another widget (or its group), it goes home as before.

**Flaws:**
- A widget can stay behind a window on a monitor that isn't its home for a long time, as long as every spot everywhere is covered.

**Open:** none.

# 005 Replaces Caelestia
Status: accepted · Source: you

**Decision:** Fully replace Caelestia with my own shell. Borrow Caelestia code where it does things right.
**Why:** Caelestia gets a lot right, but I want my own thing.

**Flaws:**
- **License:** Caelestia shell is GPL-3.0, so any copied code makes this repo GPL-3.0 too. Fine for a personal project, but decide it now. → 014
- **Switchover gap:** it isn't a daily driver until it covers what you use daily, and two shells can't both own notifications, lock, etc. → 015
- **Copying drags in its design.** Borrow services (data and logic), not UI, or it ends up looking like Caelestia in orange.

**Open:** Which Caelestia parts are worth borrowing? Decide per feature in 012.

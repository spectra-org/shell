# 004 Screen space
Status: deferred · Source: you

**Decision:** Bar placement is **per design** (021). The LCARS design will probably have one always-visible bar, top or side.
**Constraint (accepted):** Nothing else may depend on where the bar sits. Moving it must be a config change, not a rewrite.

**Flaws:**
- LCARS elbows and pills are shaped for one direction. Bar parts must be built to work horizontal *and* vertical, or moving the bar won't be a config change.
- Overlays that anchor to the bar (popouts, menus) must read the bar's edge from config, never hardcode it.

**Open:** top vs side, revisit once there's something to look at.

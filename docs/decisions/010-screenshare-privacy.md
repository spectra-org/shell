# 010 Screen-share privacy
Status: accepted · Source: you (confirmed)

**Decision:** Privacy comes from *what you share* (single-window, allow-list), never from detecting content.
**Why:** Detection can fail silently. A structural rule can't.

**Flaws:**
- The "exclude a private workspace from the picker" part was never verified as possible with xdph.
- "Private workspace" was never defined.
- This is compositor/portal config, not shell code, so maybe it doesn't belong in this repo.

**Open:** verify xdph can exclude a workspace from the picker; define "private workspace".

# 015 Switchover from Caelestia
Status: accepted · Source: you

**Decision:** No rush. Replacing Caelestia is the end goal, not a near-term step. It happens once this is good enough, as one switch.
**Why:** It needs a lot of work before it's good enough to use daily.

**Flaws:**
- The final switch is a big-bang swap. Keep Caelestia config intact until the new shell has run fine for a while, so rollback is one rebuild.

**Testing (decided):** stop Caelestia, run this, restart Caelestia after.
**Flaw:** while testing, Caelestia lockscreen/idle-lock is off too. Fine at the desk, just know it.

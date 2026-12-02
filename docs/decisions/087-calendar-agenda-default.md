# 087 Calendar: Agenda is the default view
Status: done · Source: you (2026-11-21) + inferred

**Decision:** the calendar widget starts in Agenda, at every size, collapsed, expanded and docked (you: "month view is still ugly, make it not the default. agenda is the only good one."). `[calendar.widget] view` defaults to `"agenda"`; `"auto"` stays and now also means Agenda at every size (inferred; it was S agenda, M/L month). `"month"`, `"week"`, `"days"` stay as options. The header switch reads Agenda | Week | Month (inferred: the default first).

**Why:** the month view (MO1-MO3, 067) still looks wrong to the user; Agenda is the one they like.

**Flaws:** "auto" no longer differs from "agenda" (kept so configs keep working; it may mean something by size again once a month look is liked). The month view isn't fixed, only out of the way.

**Open:** a month redesign (later, not asked for).

# 065 Bar popouts join the screen edge instead of a gap
Status: done · Source: you ("big menus and importantly the sound panel should be attached to the bottom of the screen and not have the weird gap directly on bottom") + inferred

**Decision:** A bar popout (050: tray menus, audio, any later one) that would reach the top or bottom of the screen is attached to that edge, flush, instead of stopping one corner radius short (today's gap).
- **Attached at the bottom:** its bottom edge is the screen edge. The corner at the bar is square (bar, popout and screen edge meet), and the outer corner is a concave fillet that runs along the screen edge, like the launcher drawer (051). Same at the top.
- **When (inferred):** when centring on the icon would bring it within one fillet radius of the edge (the cases that had the gap). Otherwise it stays centred on its icon with fillets at both ends, as before.
- **Height:** an attached popout may use the screen height minus one fillet (the other end still needs its fillet); longer content scrolls, as before.
- **Floating bar (outlined style):** unchanged. It floats beside the floating bar with the same gap on every side (inferred: a floating look has no flush edges).

**Inferred:** no config key; the gap was a side effect, not a picked variant.

**Flaws:**
- Near the edge the popout no longer centres on its icon. It already didn't, and the icon is close to the edge anyway.

**Open:** none.

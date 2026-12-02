# 011 Alert color rule
Status: proposed · Source: inferred

**Decision:** Core exposes **semantic states** (alert, warning, normal, current mode). *How* they look is up to each design. The "red = alert only" rule belongs to the LCARS design, not core.
**Dropped:** condition green/yellow/red as a core concept (you're unsure, and it's LCARS-specific).

**Flaws:** If designs pick colors freely, an "alert" may look harmless in some design. Each design should at least make alert visually distinct. That's a design checklist item, not code.

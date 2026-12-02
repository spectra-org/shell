# 021 Core + swappable designs
Status: accepted · Source: you

**Decision:** The project is a **design-agnostic shell core**. Looks come from swappable **designs**, and LCARS is just one future design of Spectra. Others can be completely different, not just recolored.

**Split:**
- **Core (no visuals):** Rust daemon, QML services, modes, reactions, notification store, config.
- **Design (all visuals):** layout, bar shape and placement, overlays, animations, themes.
- A design reads core state and calls core actions. Core never knows which design is active.

**Why:** LCARS may not be the end goal. The useful part (context-awareness) shouldn't be locked to one look.

**Flaws:**
- **Unproven boundary:** with only one design, core quietly picks up design assumptions. Build a **second, deliberately different design** early (even an ugly minimal one) to prove the split.
- Swapping a whole QML tree at runtime is harder than a restart. Decide: restart to switch design, or live switch? Restart is much simpler.
- Each design has to implement all tier-1 UI itself, which is duplicated work. Shared *unstyled* building blocks (lists, popups, sliders) in core reduce that, but risk making every design look alike.
- **Repo name** `lcars-shell` no longer fit. → settled: the project is Spectra (066)

**Open:** restart vs live design switch.

# 183 Desktop widgets: steady placement, an expanded calendar that lets go
Status: accepted · Source: a second user's reports (relayed by you, 2026-12-21) + inferred

**Reports:** "calendar widget expands and is then blocking"; "multiple widgets on one screen move around weirdly when blocked by a float window, weird anim".

**Causes (nested Hyprland 0.57.2 probe, `tools/widgets-test/live.sh`; rule tests):**
- **Blocking:** the expanded card took `Exclusive` keyboard and a Hyprland focus grab (067). The grab keeps pointer and keyboard focus on the card's surface outside the card; with `Exclusive` Hyprland refuses window focus. Moving onto a window: Hyprland reports the window active, but the card stayed expanded and kept the keyboard (Qt `activeFocus` true) until a click; that click only ended the grab.
- **Reshuffle:** every commit placed movers from scratch in id order, so a mover sitting on a free corner was pushed away by another mover taking that corner (test "one mover never pushes another" failed on the old rules), and a moved widget jumped to any spot earlier in 056's order as soon as one freed up.
- **Odd motion:** a new target during a slide waited for the whole slide (out 200 ms + in 600 ms) and then ran another one: a chain. A hand pausing mid-drag (250 ms settle) committed mid-drag positions.

**Decision (inferred):**
- **Calendar:** the expanded card is not modal. It takes the keyboard on a click (`OnDemand`; Esc works) and collapses when the keyboard goes elsewhere (a click on a window; with follow_mouse the pointer on a window) or the pointer has been off the card for 0.8 s. Exclusive keyboard and the focus grab stay only while a popover, sheet or editor is open (a click outside closes them, as before). The input region stays the card. `DesktopWidget` gains `keyboard`, `hasKeyboard`, `pointerInside`, `focusLost()`.
- **Placement (amends 056, 063):** a moved widget stays where it is while that place is free; it goes home as soon as home is free (056); only a widget whose place is covered looks for a new one (056's order). Kept places are claimed before anyone looks, so one mover never pushes another. Deterministic: ids order every pass.
- **Settle:** 250 ms after a change (056), **500 ms after windows only moved** (same windows and sizes: a drag).
- **Motion:** one slide per change: a new target while sliding turns it around (back in, or out from where it is) and a card that slid out goes to the newest target.

**Flaws:**
- The 0.8 s pointer-away collapse can close the card while you glance at a window next to it; the 500 ms move settle makes a dropped window's widgets move a bit later than other changes (you asked for quick in 056).
- With follow_mouse the collapsed calendar takes the keyboard when hovered (OnDemand), like other on-demand layers.
- A moved widget may stay at a farther spot even when a nearer non-home one frees up (by design: less motion).
- Hyprland sends no event for a drag, so a drag is still seen only by the 2 s rest poll first.

**Open:** whether the collapse delay or the move settle should be config keys.

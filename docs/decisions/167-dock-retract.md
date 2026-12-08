# 167 Docks retract instead of taking a column of the screen
Status: proposed (looks to pick: `docs/designs/mockups/DockRetract.dc.html`) · Source: you (2026-12-09: "ill try full laptop and other fixes when you have provided a way to not have the dock show on main monitor blocking so much space and have it rather expand/retract like game/notifciation history do") + inferred (the variants, the triggers, the defaults)

**Decision:** (mockup also at https://claude.ai/artifact/UuiTpjpZq3iQMaJis93Mff) a docked widget column (068) can retract: it leaves the screen (or shrinks to a rail) and gives the space back to the windows, and slides in over them on a trigger, like the notification history drawer (061, bind `spectra:history`) and the game panel (092, slides with game mode). Where it would cost the most, the main monitor (a laptop's only screen, where `left-of-main` falls back to), it retracts by default.

**Variants (mockup DockRetract):**
- **DH1 hidden:** gone entirely; reserves nothing; slides in over the windows on a trigger, slides out on leave or the trigger again.
- **DH2 rail:** shrinks to a slim rail at the edge with a glance (temperature, play/pause, the next event's time), reserving only the rail; expands over the windows on hover or click.
- **DH3 drawer:** like the history: only a bind (`spectra:dock`) and a click on a bar entry open it; no hover.
- **Triggers (DT):** edge hover with a delay, the bind, a bar entry, a media change (a new track peeks it for a few seconds), notifications nothing.
- **When (DW):** `retract = "main"` (default: only a dock that lands on the monitor you work on, i.e. the main monitor or a fallback onto it), `"always"`, `"never"` (today). Pinned open (a click, like a pinned popout): it reserves its space again until unpinned.

**Why:** on one screen the dock is a permanent column beside every window; the game panel and the history already show the better shape: there when wanted, gone otherwise.

**Flaws:**
- Sliding over windows hides their edge while open; reserving would reflow the windows each time (Hyprland re-tiles), which is worse.
- Hover at a screen edge competes with the bar's edge (the bar on the same side) and with the OSD hover strip.
- A retracted dock can't show what changed (a new track) unless it peeks.

**Open:** your picks; whether the bar shows a dock entry when retracted; per-dock settings (`[dock.left]` vs one global).

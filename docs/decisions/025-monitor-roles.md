# 025 Monitor roles
Status: done · Source: you

**Decision:** Monitors have roles, set in config. Modules place things by role, never by port name.

| Role | Used for | Yours |
|---|---|---|
| **main** | game, movie, work | DP-1 (ultrawide, middle) |
| **comms** | Teams / Matrix / Discord calls (camera on top) | DP-3 (right) |
| **media** | YouTube, music, side stuff | DP-2 (left) |

**Default without config:** the largest monitor = main, others unassigned.

**Ideas this enables:**
- Call/mic/camera indicator → on **comms**
- MPRIS controls (020) → on **media**
- Notification popups → on whichever monitor isn't **main** while gaming

**Flaws:**
- **Stats + call on comms (decided):** gaming + Discord call is common, so both share the comms monitor. Stats must **reserve space** (a panel that shrinks the window area), never float over the call.
- Monitor names change when cables move. Match by model/serial (Hyprland `description`), not `DP-1`.
- Monitors added or removed at runtime → roles re-resolve.
- Roles are "most of the time". A single role per monitor might be too rigid later. Fine for now.

**Implemented by 032** (roles in the daemon state, `desc:` matching). Stats still use "right of the game".

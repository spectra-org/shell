# 007 Where automations live
Status: accepted · Source: you + inferred

**Decision:** One Rust binary that runs as both daemon and CLI (`spectra daemon`, `spectra <cmd>`). It detects context and runs automations. The QML shell only displays.
**Why:** Portability (016). A shell crash doesn't kill automations. Testable outside QML.
**Precedent:** Caelestia already splits this way: QML shell + C++ plugin + **Python** CLI. A single Rust binary skips the Python and its deps.

**Rejected: option 3 (Hyprland/NixOS config).** Nix config only works on NixOS, which kills portability. Hyprland rules may still be *generated* by the daemon, but are never the source of truth.

**Flaws:**
- Two languages (QML + Rust). Every feature needs to decide which side owns what.
- Needs an IPC protocol between shell and daemon. → 017
- A daemon is another process to start, supervise and keep in sync. Version mismatch between shell and daemon is a real failure mode.
- Easy to over-engineer: don't build a plugin/rule system until the hardcoded reactions run out (old spec was right about that).

**Open:**
- Daemon (always running) or CLI only (called by hooks, nothing resident)? A daemon is needed if anything watches events continuously. Context detection does, so daemon is likely.
- Does the daemon also own system data (CPU, audio, etc.), or does the shell read those itself?

# 023 Feature modules (modular monolith)
Status: accepted · Source: you + inferred

**Decision:** One daemon binary, one shell. Every feature (weather, media, notifications, gaming, …) is a **self-contained module** with clear borders. Extending = add a module, rebuild.

**A module is:**
- **Rust:** one crate in a Cargo workspace (`crates/weather/`): its state, its context sources, its actions.
- **QML:** one folder (`modules/weather/`): its service (data only, no visuals).
- **Per design:** its UI lives in the design (021), e.g. `designs/spectra/weather/`.
- **Config:** one home-manager option block (`features.weather.enable`, `.settings`).

**Rules:**
- Modules never import each other. They talk through a **core event bus** (event `game.focused` → the notifications module reacts). This is what keeps them independent.
- Core = event bus + modes + config + IPC. Small, and owns no feature.
- Disabled module = not running (runtime config). Compile-time removal (Cargo features) only if size or deps ever matter.

**"Domain-driven":** yes to the *idea* (one domain per module, own language, clear borders). No to DDD ceremony (aggregates, repositories, layers). Overkill here.

**Flaws:**
- **Event bus = the hidden API.** Solved by typing it: the `Event` enum in `crates/core/src/bus.rs` *is* the event list. A typo is a compile error.
- **Reactions span domains** (game → notifications off). Who owns that rule? Proposed: **modes** (020) own cross-module rules, and modules only emit events and expose actions.
- Same Rust↔QML split per feature. Every feature has to decide what goes in Rust vs QML. Rule of thumb: logic/state → Rust; anything Quickshell already does well (PipeWire, MPRIS, Hyprland) → QML service.
- Third parties can't extend without forking. Accepted.

**Open:** module list = 012 features + context sources (008, 009).

**Ready for (no code yet):** a `notifications` module (026) follows the same shape as `gaming`/`stats`:
- a crate that owns the D-Bus name
- events like `NotificationAdded` on the bus
- its own `Config` block for per-app rules (027)
- popups/history only in designs

The rule matcher stays inside that crate until a second module needs per-app rules. Only then does it move to core.

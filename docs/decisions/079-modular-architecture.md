# 079 Modular architecture: features fully on their own, designs that inherit
Status: accepted (phased in 112) · Source: you (2026-11-21: "doesn't properly use atomic domain-driven design. I'd like more small reusable files and clear separation of concerns and nested dirs … as modular and swappable as possible, complete separation between features like music or calendar, and easy to add more designs/themes that can reuse as much as convenient") + inferred

**Decision:** 023 made real. A feature (calendar, music, weather …) owns everything about itself in one crate and one QML module; the daemon, the socket server, the CLI, `core`, `Daemon.qml` and the design's composition name no feature. Each side has **one list** where features are registered. Designs are nested per feature and can **extend** another design, so a new design or theme overrides only what differs. The wire protocol (v1) does not change.

**How (inferred):**
- **Rust:** a small `Feature` trait in `spectra-core` (name, config key + parse, start the daemon module, handle its client messages, its CLI subcommands, its state slice). `crates/spectra/src/features.rs` is the only list, each entry behind a Cargo feature (`default = all`). `core` keeps the bus with the shared *context* events only (windows, game, sharing, share hold, modes, roles, exposure, config), the runtime, the protocol envelope (`hello`, `state`, `error`, routing by `type`) and shared types. Every feature-specific type in `core/src/model.rs` (1969 lines), `bus.rs` and `protocol.rs` moves into its crate. `State` = context fields + one JSON slice per feature, serialized flat as today.
- **Inside a crate:** nested dirs by concern, small files: `config`, `model` (state slice, wire types), `proto` (its client/server messages), `cli/`, `service/` (the daemon module, split by job), `ports/` (traits: `MusicSource`, `Player`, `SecretStore`, `Recorder`, `Transport`, `Clock`) and `adapters/` (Subsonic, mpv, CalDAV, gpu-screen-recorder …), `tests/` split by area.
- **QML:** `core/` (Daemon transport with one generic `message` signal and `DaemonChannel`, Theme, Features), `platform/` (the Hyprland wrapper incl. focus grabs (016), audio, placement), `kit/` (pure helpers: fzf, formatting), `modules/<feature>/` (data only, as now; each handles its own daemon messages). `designs/<d>/` = `tokens/` (Look split), `blocks/`, `motion/`, `frame/` (drawers, popouts, desktop widget, the place hosts float/drawer/dock/widget/window), `features/<feature>/` (its windows, bar/lock/dock entries, pages), `parts.js` (the design's one list: part key → file) and `design.json` (`extends`).
- **Extension points instead of names:** the bar's entries, the lock's entries, the dock's sections, global shortcuts (and their Caelestia aliases, 053) are filled from `parts.js`; `BarContent`, `LockView`, `WidgetDockBody`, `Dock.qml` and `compat/` stop naming weather, calendar, media.
- **A new design** = `design.json` with `extends: "minimal"` + its own tokens and the parts it overrides; everything else comes from the parent. **A new theme** = a scheme JSON (047, unchanged) and optionally a style token file (filled/outlined/flat become data in `tokens/styles/`).
- **Small files:** aim < 300 lines, 500 the ceiling (tests excluded); one component per QML file; one concern per Rust file.
- **Enforced:** `crates/spectra/tests/architecture.rs` (runs in `cargo test --workspace`) checks crate deps, QML imports (a module never imports another module; a design feature folder never imports another feature's folder; `Quickshell.Hyprland` only in `platform/`), and file sizes against a shrinking allowlist (a ratchet: new violations fail, old ones may only go away).
- **Order:** after `music` is merged; Rust and QML tracks run in parallel because the wire stays the same (a golden test pins it first). Every step leaves tests green and the shell loadable.

**Flaws:**
- **A trait and a registry are indirection.** Finding "who handles `calendar_create`" means the registry, not one big match. Mitigated by the naming rule (`type` prefix = feature name) and `spectra status --features`.
- **State slices are JSON inside the daemon,** so a feature's state is typed in its crate but not in `core`; cross-feature reads of another slice are not allowed (and not needed today).
- **QML loads parts by URL** (Loader + `parts.js`), not by type name: a typo shows at runtime, not at load. The architecture test checks that every `parts.js` path exists.
- **Lots of file moves.** `git log --follow` survives, blame gets noisier; branches open during a move conflict (hence music first).
- **Cargo features multiply combinations.** Only "all" and "none" are checked by test.
- **The "look" config (048) is minimal's,** but lives in `crates/theme`. A second design's own style names need a pass-through (Open).

**Open:**
- QML layout: design-first (`designs/<d>/features/<f>`, recommended, keeps 021: a design is one folder) or feature-first (`modules/<f>/ui/<d>`).
- Cargo features now (recommended: one line each once the registry exists) or later.
- Hot reload per feature (restart only features whose config subtree changed) — possible after the registry; not part of this.
- `[look]` for other designs: pass unknown `[look.<design>]` tables through to `state.look` untouched.

# core: notes for agents
Read the root AGENTS.md first; this file adds the rules for core. Tier: stable.

## Rules
- Dependencies: `spectra-rt`, `spectra-macros`, and of the apps only their core crates (`spectra-music-core`, `spectra-calendar-core`) for the model; never a feature crate or an app's service crate.
- Re-export the runtime as `spectra_core::rt`; crates use it (tests `#[spectra_core::rt::test]` or `(paused)`), never a runtime crate directly.
- The `Event` enum is the event list; client requests go out as `Event::Client`, so the server stays feature-blind. No new feature names in core beyond what the model needs (079).
- A protocol change updates `docs/protocol.md`; v1 is kept compatible (old fields stay, e.g. `sharing.indicator`).
- Privacy: `state.music` carries only what `MusicInfo::for_host` leaves (the track's duration and media kind); new private fields in `MusicInfo` must be stripped there too. No window titles in any model type (009).
- The default scheme here and the built-in default in [`kit: qml/core/Theme.qml`](https://github.com/spectra-org/kit/blob/master/qml/core/Theme.qml) stay identical.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen` and commit both.

## Gotchas
- `Feature::start` must subscribe to the bus synchronously: the daemon starts the first task only after every feature started, and a task that fails stops the daemon.
- `Dirs` paths already end in `spectra`; `state()`/`cache()` create nothing, they only fail without a home.
- Modes publish only on change; a manual mode overrides detection until `auto` (memory only, reset by a config reload).
- `protocol.rs` is large because of its tests; the size check counts Rust up to `#[cfg(test)]`.

## Live test
1. `nix develop -c cargo test -p spectra-core`.
2. Daemon on a temp `SPECTRA_SOCKET` with a temp `SPECTRA_CONFIG` (check config from the root AGENTS.md) and `XDG_STATE_HOME`; `spectra status` with that `SPECTRA_SOCKET` prints the state (the protocol test in `cargo test -p spectra --test all server` covers hello first).
3. `spectra mode gaming on` against it: `modes` in the next state has `gaming`; `spectra mode gaming auto` clears it.
Details: docs/running.md (fast start, config hot reload).

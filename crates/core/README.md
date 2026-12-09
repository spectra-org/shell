# spectra-core

The core every daemon feature builds on: the event bus, the modes, the client protocol (socket messages), the state model the shell reads, and the `Feature` trait the daemon starts features through. Used by every feature and client crate and by `crates/spectra`.

## How it works now
- Bus (`bus.rs`): one broadcast channel of `Event`s; the `Event` enum is the list of everything features tell each other. Client requests reach their feature as `Event::Client(ClientMsg)`, so the server needs no feature knowledge.
- Feature (`feature.rs`): `Feature { name, start(ctx) -> Vec<Task> }`; `Ctx` has the bus, `Dirs` (`<state|cache|config>/spectra/...` from XDG with HOME fallbacks) and `first` (daemon start, not a reload). Each feature crate implements it in its `src/feature.rs`; the daemon lists them in `crates/spectra/src/features.rs`.
- Modes (`modes.rs`): the active mode set from `GameChanged`, `SharingChanged` and manual requests (`spectra mode gaming|sharing on|off|auto`); `ModesChanged` only on change. `ModesFeature` is the first feature started.
- Protocol (`protocol.rs`): Unix socket, one JSON object per line, `hello` (version 1) first, then `state` and replies; `ClientMsg` / `ServerMsg`. Described in `docs/protocol.md`.
- App launch (`launch/`): an app the daemon starts for the user (launcher `run` rows, the recording's xdg-open) runs in its own systemd scope `app-spectra-<id>-<random>.scope` under `app.slice` (`systemd-run --user --scope`), so a restart of spectra.service leaves it running; without `systemd-run` or a user manager, or when systemd-run fails before the app runs (a marker file the scope deletes tells), it starts directly in its own process group (169). The shell's QML does the same in `shell/core/AppScope.qml`.
- Model (`model/`, `game.rs`): the state's types per area (bar, desktop and monitors, roles, selectors, sharing, theme, lock, media, weather, osd, tray, widgets...). The calendar and music types come from `spectra-calendar-core` and `spectra-music-core` (re-exported as `calendar`, `music`).
- Monitor selectors (`model/selector.rs`): roles, `make:`/`model:`/`serial:`/`desc:` and connectors, shared by every config key that names a monitor.
- Runtime choices (`choices.rs`): small per-module JSON files under `$XDG_STATE_HOME/spectra/`; missing or unreadable start from the default (an unreadable one is kept as `<file>.corrupt`).
- The shipped scheme `schemes/catppuccin-macchiato.json` is embedded here as the default theme.
- `rt`: re-exports `spectra-rt` (and `#[rt::test]` from `spectra-macros`), so crates never name a runtime; `fsutil::write_atomic` for small files.
- History: decisions 017 (socket + JSON lines), 020 (reactions and modes), 023 (modular monolith), 118 (features register themselves, `Event::Client`), 120 (runtime choices) (docs/decisions/).

## Files
- `src/bus.rs`: `Bus`, `Event`
- `src/feature.rs`: `Feature`, `Ctx`, `Dirs`, `Task`
- `src/modes.rs`: modes and `ModesFeature`
- `src/protocol.rs`: socket messages and their tests
- `src/launch/`: starting apps in their own scope (`Launch`, `unit_name`, `probe`, `run`, `start`)
- `src/model.rs`, `src/model/`, `src/game.rs`: the state types
- `src/choices.rs`: runtime choices; `src/fsutil.rs`: atomic writes
- `schemes/catppuccin-macchiato.json`: the default scheme
- `docs/protocol.md`: the protocol in prose

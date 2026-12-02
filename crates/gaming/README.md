# spectra-gaming

Game detection for the daemon: it decides which window on screen is a game, switches game mode, and keeps a game session that outlives the game leaving the screen. The stats overlay, clips and the sound card build on it.

## How it works now
- Input: the window snapshot from `crates/hyprland` (`WindowsChanged`), never titles. Output: `GameChanged` (game mode, via `spectra_core::modes`) and the session in `state.gaming`.
- Rules, in order (the first that hits decides): your unmarks and marks (`games.json` in the state dir), `[gaming] not_games`, the window's content type "game", a process or parent carrying a Steam game id, `[gaming] games` (class patterns, regex), a desktop file with `Categories=Game` (re-read within 5 s of a change), a parent named in `[gaming] launchers`. `spectra game why <class>` prints them step by step.
- `/proc`: only the exe link, `comm`, `stat` and the two Steam keys (`SteamAppId`, `SteamGameId`) of `environ`; nothing is logged or stored.
- Session (`session.rs`, pure): starts when a game comes on screen, survives it leaving for `[gaming] session_grace_s` (default 300, 0 ends at once), ends when the grace runs out or its window and process are gone (checked every 5 s).
- `[gaming.overlay]` (place `panel` default, `strip`; `card` is a config error, not built), `[gaming.clips]` (off by default; recorded by `crates/capture`), `[gaming.mixer] voice`: plain settings here, used by the shell and capture.
- `spectra game` (CLI in `crates/spectra/src/cli/game.rs`): windows, mark, unmark, reset, marks, why, status; answered through `GameQuery`/`GameReply`.
- Shell: `shell/modules/stats` (data), `shell/designs/minimal/game` and `StatsPanel.qml` (the overlay).
- History: decisions 008 (detect "on screen"; its method replaced by 057), 057 (rules, marks, `spectra game`), 092 (sessions, overlay redo) (docs/decisions/).

## Files
- `src/detect.rs`: `[gaming]` config, the rules and the explanation (`why`)
- `src/desktop.rs`: desktop file reader and index
- `src/procs.rs`, `src/steam.rs`: process ancestry and the Steam environment check
- `src/marks.rs`: `games.json`
- `src/session.rs`: the game session
- `src/settings.rs`: `[gaming.overlay]`, `[gaming.clips]`, `[gaming.mixer]`
- `src/lib.rs`: the loop; `src/feature.rs`: the daemon feature
- `shell/modules/stats/`, `shell/designs/minimal/game/`: the overlay; `tools/game-test/`: its JS tests; gallery pages `Stats`, `GameStrip`

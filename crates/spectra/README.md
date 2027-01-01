# spectra

The `spectra` binary: the daemon that starts every feature and serves the shell over a Unix socket, `spectra shell` (daemon plus its Quickshell child), and the command line (`status`, `mode`, `record`, `game`, `wallpaper`, `config`, the app forwarders...). What the user runs and what home-manager's `spectra` service starts.

## How it works now
- Features (`src/features.rs`): the one list of features in start order, the only place that names them all; each comes from its crate's `Feature` impl. Wiring between features (capture gets Hyprland's monitors, the launcher gets which features are on) happens there too, plus the daemon's own `CoreFeature` (dock, compat, share indicator config, config warnings, state cache).
- Settings (`src/settings.rs`, in the core part): `{"type":"settings","page"}` (`spectra settings [page]`, the launcher rows) bumps `state.settings_window.open` and sets its `page` (a known one, else none); the window is the shell's.
- Daemon (`src/daemon.rs`): starts the features on one bus, serves the socket (`SPECTRA_SOCKET`, else `$XDG_RUNTIME_DIR/spectra.sock`), stops when a task fails. A second instance is refused.
- Server (`src/server.rs`, `server/`): one client per connection; `hello` first, the first `state` once wallpaper and bar are known (at most 1.5 s, 096); requests with a reply answered in `server/dispatch.rs`, all others go to features as `Event::Client`.
- Config (`src/config.rs`): `SPECTRA_CONFIG`, else `~/.config/spectra/config.toml`; one struct of every feature's config; unknown `[bar]`/`[lock]` entries are left out and listed as `config_warnings` (094). Hot reload (`src/watch.rs`): polled every 500 ms, applied once unchanged for 300 ms; valid: every feature restarts in-process (socket, shell and qs stay); invalid: the old config stays, `spectra status` shows `config_error`.
- Schema (`src/schema/`): the JSON Schema of each config file from the Rust config types and the Nix options made from it (`spectra config schema|nix|check`); generated files in `nix/options/generated/` and `docs/options.md`.
- Shell (`src/shell/`): `spectra shell [-d]` runs the daemon and supervises `qs` (`--qs`, else `SPECTRA_QS`, else PATH; `--shell-dir`, else `SPECTRA_SHELL_DIR`, else the package's share dir, else `./shell`), "shell: " log prefix. `shell/env.rs` (148): qs alone gets `mesa_glthread=false` and, with `[shell] renderer = "vulkan"` (read at every qs start), `QSG_RHI_BACKEND=vulkan`, each unless already set; `SPECTRA_SHELL_ENV` names them so the shell unsets them for the apps it starts.
- State cache (`src/state_cache.rs`): the desktop's look in `$XDG_STATE_HOME/spectra/state-cache.json`, so the shell draws from its first frame (096). `src/startup.rs`: `SPECTRA_STARTUP_DEBUG=1` timing lines.
- CLI (`src/cli.rs` + `src/cli/`): the commands (`args.rs`), the daemon connection (`client.rs`), one file per command group; `spectra music|home|calendar ...` forward to the apps' binaries.
- `src/legacy.rs`: points at data from before the rename (lcars), never moves it.
- History: decisions 007 (automations in a Rust daemon + CLI), 017 (socket + JSON lines), 058 (one command), 059 (hot reload), 096 (fast start), 107 (typed Nix options from the Rust config), 118 (features register themselves, the CLI split) (docs/decisions/).

## Files
- `src/main.rs`, `src/lib.rs`
- `src/features.rs`: the feature list
- `src/daemon.rs`, `src/server.rs`, `src/server/`: daemon and socket
- `src/config.rs`, `src/watch.rs`: config and hot reload
- `src/schema/`: JSON Schema and Nix options
- `src/cli.rs`, `src/cli/`: dispatch; the commands (`args`), the connection (`client`), then by group (apps, brightness, capture, config, daemon, game, notifications, wallpaper)
- `src/shell/` (supervisor, qs environment), `src/state_cache.rs`, `src/startup.rs`, `src/legacy.rs`
- `tests/all.rs`: the one integration test binary; `tests/architecture.rs` (app boundaries), `tests/units.rs` (unit rules), `tests/size_imports.rs` (file sizes, imports; allow-list `tools/arch-allow.txt`), `tests/scroll_views.rs`, `tests/nix_options.rs`, `tests/themed_icons.rs`, plus daemon, server, reload, startup, state cache tests

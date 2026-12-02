# 059 Hot reload: config and dev
Status: done · Source: you + inferred

**Decision:** Changes apply while running (you: "proper hot reload … config update should be hot reloading shell").

**Config:** the daemon watches its config file (`SPECTRA_CONFIG` or `~/.config/spectra/config.toml`, including when an editor replaces it or it is a symlink into the Nix store that is re-pointed). On a change (inferred: 300 ms after the last write):
- **Valid:** the daemon restarts its modules with the new config in-process (the socket, `spectra shell` and the shell process stay); the shell gets a fresh hello + state and updates (theme, look, bar, OSD, widgets, …). Logged as "config reloaded".
- **Invalid:** nothing changes; the error is logged (and shown by `spectra status` as `config_error`, additive) until a valid config arrives.
- **Kept:** everything in state files (history, launch counts, wallpapers, game marks, weather cache). **Lost (inferred):** what lives only in memory: manual mode overrides (back to auto), open notification popups, a pending lock request; a running recording keeps recording (its process is separate) but may lose its indicator until the next state.
- The run notes' "read at daemon start (restart to change)" go away.

**Dev:** QML already reloads by itself (Quickshell watches the files; `tools/dev` uses the repo's `shell/`). `tools/dev --watch` also rebuilds on changes under `crates/` and restarts `spectra shell` (inferred: with watchexec from the dev shell).

**Notifications over a reload:** the new modules ask for the D-Bus name again for up to 3 s (every 100 ms), because the old connection may not have let go yet; checked in a private bus over three reloads (the name stayed owned).

**Flaws:**
- **A full module restart** for any change, even a colour: simple and uniform, but a moment without daemon state (the shell keeps its last view).
- **Memory-only state is lost** on each reload (above).

**Open:**
- none.

**Built (2026-11-20):** `crates/spectra/src/watch.rs`: a poll every 500 ms (no inotify crate in the lockfile), each poll re-resolves symlinks (`canonicalize`) and compares the target's path, device, inode, size, mtime and ctime, so in-place writes, rename-over saves and a re-pointed store link all count; fires once unchanged for 300 ms. `daemon::run_reloading`: one bus and one server for the daemon's life; a settled change is loaded with `config::load_from` (the startup validation); identical text is skipped (a plain save does nothing); valid → module tasks aborted and awaited, started again by `modules()` (main.rs; `[lock] at_start` only at the first start), `ConfigReloaded` published; invalid → `ConfigError` (state `config_error`, so `spectra status` shows it). Server: on `ConfigReloaded` every client gets `hello` + state again over the same connection, the old values stay for 3 s (`SETTLE`) while the new modules republish, then what nobody republished is dropped (inferred: no blank view, no stale leftovers of a module turned off). Shell: a `Daemon.hello` signal; lock, idle and weather re-report on it instead of on connect. Tests: watcher units (debounce, rename, symlink re-point, missing), server reload tests, `tests/reload.rs` (real watcher and loader with the theme module: style change, invalid keeps the old values with `config_error`, revert clears it, symlink re-point). Real run (temp socket/config/state, SPECTRA_LOCK_PREVIEW=1): style → flat reloaded with qs untouched, an invalid style set `config_error` and kept flat, a valid edit cleared it.
`tools/dev --watch`: watchexec (added to the dev shell) runs inside `nix develop`, restarting on changes under `crates/`, `Cargo.toml`, `Cargo.lock` (`rs,toml,lock,json`; `.gitignore`d `target/` skipped) with SIGTERM; each round is `tools/dev --watch-run <env file>`: `cargo build` in the dev shell, then `env -i /bin/sh -c '. <env file>; exec spectra shell …'` with the caller's environment saved by `export -p` before entering the dev shell (a 0700 temp dir, removed on exit). A failed build leaves spectra stopped until the next change (inferred: watchexec stops the old run before the build). Checked: the `--watch-run` round under the dev shell started spectra with the caller's environment (no IN_NIX_SHELL, the caller's PATH and SHELL); watchexec itself not run here (not in the local store, no network).

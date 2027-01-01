# spectra: notes for agents
Read the root AGENTS.md first; this file adds the rules for the spectra binary (daemon + CLI). Tier: stable.

## Rules
- `src/features.rs` is the one list of features in start order and the only place that names them all. `src/nodes.rs` (196) is the router's setup: the node dirs, the contracts (`spectra-contracts`) and the daemon nodes this binary links (a new Rust node: its factory, one line there); the server starts the router and hands v2 lines to it (`server/dispatch.rs`). A new feature: its crate's `src/feature.rs` plus one line there. A new kit or own binary instead: its README and a line in `tests/units.rs` (`KITS` or `OWN_BINARIES`), which checks all three.
- CLI: `src/cli.rs` holds the dispatch, `src/cli/args.rs` the commands and their flags, `src/cli/client.rs` the daemon connection, `src/cli/` one file per command group; a new command: its variant in `args.rs`, an arm in `cli.rs`, its code in its group file.
- `src/schema/` (107): the config files' JSON Schema from the Rust config types and the Nix options made from it (`spectra config schema|nix|check`).
- Config types (107): every config crate (and the apps' core crates) depends on `schemars`; a config type derives `schemars::JsonSchema` (doc comments become the option docs; a range `validate()` checks also goes in `#[schemars(range(min = .., max = ..))]`). After a change run `tools/nix-options/gen` (rewrites `nix/options/generated/*.nix` and `docs/options.md`; `tests/nix_options.rs` and `nix flake check` fail until you do) and commit both. New generated files: `git add -N` first.
- Integration tests are one binary, `tests/all.rs` (`autotests = false`): add a `mod` line per new file in `tests/`, or it never runs (a test checks this).
- Spectra reaches apps only through their core crates and QML packages (`tests/architecture.rs`); a feature crate never depends on another (`tests/size_imports.rs`).
- Never touch the user's running daemon, `spectra shell`, qs or the default socket; never kill a process you did not start (record `$!`).

## Gotchas
- A failed feature task stops the whole daemon; a config reload restarts every feature (memory-only state like manual modes resets).
- `spectra shell` refuses a second instance; `tools/dev --watch` restarts only `spectra daemon` and keeps one qs beside it.
- The first `state` waits for wallpaper and bar (at most 1.5 s); tests that read state must allow that.
- Scheme files are not watched: change the config (even a comment) to pick up a changed scheme.
- Build: `cargo build` and `cargo test` share one build; no feature only in `[dev-dependencies]` (it builds every crate twice). Worktrees use `CARGO_TARGET_DIR=$HOME/.cache/spectra/agent-target CARGO_INCREMENTAL=0`.

## Live test
1. `nix develop -c cargo test -p spectra` (and `cargo test --workspace` before handing over).
2. `mkdir -p /tmp/lcx`; `SPECTRA_SOCKET=/tmp/lcx/s SPECTRA_CONFIG=<tmp>/config.toml XDG_STATE_HOME=<tmp>/state` with `[notifications]`, `[weather]`, `[screenshot]`, `[record]`, `[brightness]` `enable = false`; start `spectra daemon` in the background, record `$!`; `spectra status`.
3. Edit the temp config: the log says "config reloaded"; break it: `spectra status` shows `config_error`; then kill only that `$!`. Shell load check: add qs with `SPECTRA_LOCK_PREVIEW=1` for ~6 s.
Details: docs/running.md (fast start, config hot reload, unknown entries, renamed from lcars).

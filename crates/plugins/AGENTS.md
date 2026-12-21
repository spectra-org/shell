# plugins: notes for agents
Read the root AGENTS.md first; this file adds the rules for the plugin system (184). Tier: experimental.

## Rules
- A feature module: depends on `spectra-core` plus `anyhow`, `chrono`, `rustix` (process groups), `schemars`, `serde`, `serde_json`; no other Spectra crate. The bar crate owns `[[bar.custom]]` (the type is in `spectra_core::model::custom`, so both can read it).
- Every child goes through the `Spawner` port; only `adapters/shell.rs` starts processes. A `Proc` kills its whole process group when dropped: never hand a child out without that.
- Every plugin, whatever its tier, is one row in the `Registry` and reports only through its `Reporter` (`Report::Health`, `Warning`, `Value`, `Menu`). The registry alone decides what the shell sees (a module is in `modules` only while Running) and when to tell the user (one notice per stop, again only after it ran). Never send a notice or touch `state.plugins` from elsewhere.
- A menu row's `exec` stays in the daemon (`Registry::exec`); the shell gets only the row's index. Keep it so: the shell never sends a command line.
- Tests use the fake spawner (`src/tests/fake.rs`) and paused time; never run a real plugin command in a test.

## Gotchas
- async-process's `Command::from(std::process::Command)` drops stdio settings: set stdin/stdout/stderr on the async command after the conversion (`adapters/shell.rs`).
- An unplaced module never runs (Off), so a typo in a `custom:<name>` entry shows as Off in Settings, not as an error; an entry naming no module is a config error (the bar's `validate_bar`).
- Interval mode resets the tries after one good run; stream mode only after 60 s up. A script that prints one line and exits 0 in stream mode counts as a failure (it should loop, or use interval).
- The notice's tag is `plugin:<name>`; the notifications feature reports a press as `NoticeInvoked` only for notices it got as `NoticeActions`.

## Extension points (tiers 2 and 3)
- Register: in `run.rs` `run()`, where `[plugins]` entries are added as `PluginKind::Qml` with health Off: read the folder's `plugin.toml` (kind, api, slots), set `kind`, `api`, `slots`, `detail`, and start the plugin when it is enabled and placed. `Registry::add` takes any `PluginStatus`.
- Health: give each plugin a `Reporter::new(name, tx)` on the loop's channel and send `Report::Health` (Starting, Running, BackingOff with `tries`/`retry_s`, Stopped, Incompatible with a reason). Backoff, stop, the notice, the Settings card and the rail dot then follow with no further code. Use `health::Backoff` for restarts and `log::PluginLog` for the log (`<state>/plugins/<name>.log`).
- Process plugins (tier 3): start them with `Spawner::shell` (or add a `Spawner` method for an argv without `sh`); their stdout protocol is theirs, but their values go in as `Report::Value(ModuleView)` if they fill a bar slot.
- QML plugins (tier 2): the shell loads them; it reports load failures and crashes over the socket (a new `PluginOp`, e.g. `Loaded`/`Failed` with a reason), which `client()` in `run.rs` turns into `Report::Health` for that name. `PluginOp::Restart` and `Log` currently route to command modules only (`client()` looks up `Module`s): route them by `kind`.
- Placement: the bar knows `custom:<name>`; tier 2 needs `plugin:<name>` in `known_entry` / `placed()` (crates/bar) and in `BarContent.qml`, and `Setup.placed` filled from it.
- Settings › Plugins and `spectra plugin list` show every kind already; the Restart and Open log buttons show only for `command` (`SettingsPlugins.qml`): widen that when the other kinds route those ops.

## Live test
1. `nix develop -c cargo test -p spectra-plugins` (fake spawner: lines, backoff, stop, clicks, menu, notice).
2. `nix develop -c tools/plugins-test/run.sh` (tools/sandbox, a real daemon, a fake stream module; about two minutes). It sets notifications on on the sandbox's private bus and a fake `xdg-open` first in PATH.
3. `nix develop -c tools/gallery/render.sh <out> all Plugins,Settings` and look at the PNGs (Settings: the `plugins`, `plugins-sharing` states).
4. Never run `docs/examples/vpn-ctl.sh` against the real NetworkManager in a check: it brings connections up and down. Test it with a fake `nmcli` first in PATH.
Details: docs/running.md (plugins), docs/protocol.md (`plugin`, `state.plugins`).

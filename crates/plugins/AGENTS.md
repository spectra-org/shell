# plugins: notes for agents
Read the root AGENTS.md first; this file adds the rules for the plugin system (184). Tier: experimental.

## Rules
- A feature module: depends on `spectra-core` plus `anyhow`, `chrono`, `rustix` (process groups), `schemars`, `serde`, `serde_json`, `toml` (`plugin.toml`); no other Spectra crate. The bar crate owns `[[bar.custom]]` (the type is in `spectra_core::model::custom`, so both can read it).
- Every child goes through the `Spawner` port; only `adapters/shell.rs` starts processes. A `Proc` kills its whole process group when dropped: never hand a child out without that.
- Every plugin, whatever its tier, is one row in the `Registry` and reports only through its `Reporter` (`Report::Health`, `Warning`, `Value`, `Menu`). The registry alone decides what the shell sees (a module is in `modules` only while Running) and when to tell the user (one notice per stop, again only after it ran). Never send a notice or touch `state.plugins` from elsewhere.
- A menu row's `exec` stays in the daemon (`Registry::exec`); the shell gets only the row's index. Keep it so: the shell never sends a command line.
- Tests use the fake spawner (`src/tests/fake.rs`) and paused time; never run a real plugin command in a test. A fake script's `Step::Await(text)` waits for a line Spectra wrote to the program's stdin (a round trip); steps leave the script only when done, so a `select!` that drops `next()` loses no time.
- A process plugin gets only what docs/plugin-protocol.md lists: never window titles or other state. A new message is an api minor (`process/proto.rs` `API`), documented there in the same change; unknown types and fields stay ignored on both sides.

## Gotchas
- async-process's `Command::from(std::process::Command)` drops stdio settings: set stdin/stdout/stderr on the async command after the conversion (`adapters/shell.rs`).
- An unplaced module never runs (Off), so a typo in a `custom:<name>` entry shows as Off in Settings, not as an error; an entry naming no module is a config error (the bar's `validate_bar`).
- Interval mode resets the tries after one good run; stream mode only after 60 s up. A script that prints one line and exits 0 in stream mode counts as a failure (it should loop, or use interval).
- The notice's tag is `plugin:<name>`; the notifications feature reports a press as `NoticeInvoked` only for notices it got as `NoticeActions`.

## Extension points
- Register: in `run.rs` `run()`, where `[plugins]` entries are added as `PluginKind::Qml` with health Off: read the folder's `plugin.toml` (kind, api, slots), set `kind`, `api`, `slots`, `detail`, and start the plugin when it is enabled and placed. `Registry::add` takes any `PluginStatus`.
- Health: give each plugin a `Reporter::new(name, tx)` on the loop's channel and send `Report::Health` (Starting, Running, BackingOff with `tries`/`retry_s`, Stopped, Incompatible with a reason). Backoff, stop, the notice, the Settings card and the rail dot then follow with no further code. Use `health::Backoff` for restarts and `log::PluginLog` for the log (`<state>/plugins/<name>.log`).
- Process plugins (tier 3, built): `process::register` takes a `[plugins.<name>]` that is one (`launch::resolve`: config `exec` or `plugin.toml` `kind = "process"`) and leaves the rest to tier 2; ops on it route through `process::op` (by name, in the loop). The protocol is docs/plugin-protocol.md.
- QML plugins (tier 2): the shell loads them; it reports load failures and crashes over the socket (a new `PluginOp`, e.g. `Loaded`/`Failed` with a reason), which `client()` in `run.rs` turns into `Report::Health` for that name. `PluginOp::Restart` routes to command modules and process plugins; `Log` to any plugin with a log.
- Placement: the bar knows `custom:<name>` and `plugin:<name>` (`known_entry`, from `bar.plugins`, which `crates/spectra/src/config.rs` fills), `Setup.placed` has both; `BarContent.qml` draws `plugin:<name>` with `CustomEntry` (a process plugin's value): tier 2 adds its own component there for a QML plugin.
- Settings › Plugins and `spectra plugin list` show every kind; the Restart and Open log buttons show for every kind but `qml` (`SettingsPlugins.qml`): widen that when tier 2 routes those ops.

## Live test
1. `nix develop -c cargo test -p spectra-plugins` (fake spawner: lines, backoff, stop, clicks, menu, notice).
2. `nix develop -c tools/plugins-test/run.sh` and `tools/plugins-test/process.sh` (a process plugin: the VPN example against a fake nmcli, an api 2 one, a crashing one, the exit; about 20 s) (tools/sandbox, a real daemon, a fake stream module; about two minutes). It sets notifications on on the sandbox's private bus and a fake `xdg-open` first in PATH.
3. `nix develop -c tools/gallery/render.sh <out> all Plugins,Settings` and look at the PNGs (Settings: the `plugins`, `plugins-sharing` states).
4. Never run `docs/examples/vpn-ctl.sh` or `vpn-plugin.sh` against the real NetworkManager in a check: it brings connections up and down. Test it with a fake `nmcli` first in PATH.
Details: docs/running.md (plugins), docs/protocol.md (`plugin`, `state.plugins`).

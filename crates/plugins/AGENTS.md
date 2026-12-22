# plugins: notes for agents
Read the root AGENTS.md first; this file adds the rules for the plugin system (184). Tier: experimental.

## Rules
- A feature module: depends on `spectra-core` plus `anyhow`, `chrono`, `rustix` (process groups), `schemars`, `serde`, `serde_json`, `toml` (plugin.toml); no other Spectra crate. The bar crate owns `[[bar.custom]]` (the type is in `spectra_core::model::custom`, so both can read it).
- Every child goes through the `Spawner` port; only `adapters/shell.rs` starts processes. A `Proc` kills its whole process group when dropped: never hand a child out without that.
- One kind of plugin: a program, a look or both (decision 184, 2026-12-22). Never bring back "kinds" (command module, QML plugin, process plugin) in code, docs or UI; say "a program" (`interval`, `running`, `stream`) and "a look".
- Every plugin is one row in the `Registry` and reports only through its `Reporter` (`Report::Health`, `Warning`, `Value`, `Menu`). The registry alone decides what the shell sees (a module is in `modules` only while Running) and when to tell the user (one notice per stop, again only after it ran). Never send a notice or touch `state.plugins` from elsewhere.
- A menu row's `exec` stays in the daemon (`Registry::exec`); the shell gets only the row's index. Keep it so: the shell never sends a command line.
- Tests use the fake spawner (`src/tests/fake.rs`) and paused time; never run a real plugin command in a test. A fake script's `Step::Await(text)` waits for a line Spectra wrote to the program's stdin (a round trip); steps leave the script only when done, so a `select!` that drops `next()` loses no time.
- A running program gets only what docs/plugins/protocol.md lists: never window titles or other state. A new message is an api minor (`process/proto.rs` `API`), documented there in the same change; unknown types and fields stay ignored on both sides.

## Gotchas
- async-process's `Command::from(std::process::Command)` drops stdio settings: set stdin/stdout/stderr on the async command after the conversion (`adapters/shell.rs`).
- With a program and a look, the program's health is the plugin's (`Host` reports no Running for it); a look's failure stops the program and holds the plugin in the registry (`Registry::hold`) until a restart: a queued Running from the program must not undo the Stopped.
- An unplaced program never runs (Off), so a typo in a `plugin:<name>` entry shows as Off in Settings, not as an error; an entry naming no module is a config error (the bar's `validate_bar`).
- Interval mode resets the tries after one good run; stream mode only after 60 s up. A script that prints one line and exits 0 in stream mode counts as a failure (it should loop, or use interval).
- The notice's tag is `plugin:<name>`; the notifications feature reports a press as `NoticeInvoked` only for notices it got as `NoticeActions`.

## Extension points
- Register: `Live::register` (`live.rs`), once per `[plugins.<name>]` at start and again on a Restart of one with nothing running; `load::read` reads the folder (manifest, program, look checks, placement) and says what should run; `Live::start` picks the runner by the program's mode. `[[bar.custom]]` goes through `Live::inline`. `Registry::add` takes any `PluginStatus`.
- Ops: in `run.rs` the look's ops (`loaded`, `failed`, `run`, `stream`, `stop`, `log_line`) go to `Host`, `send` to `Live::send`, `restart` to `Live::restart`, clicks/menu/pick to `Live::act` (a running program's to `process::op`). Looks' argv goes through `Spawner::shell` quoted (`qml/calls.rs` `quote`).
- Placement: the bar knows `custom:<name>` and `plugin:<name>` (`known_entry`; a `[[bar.custom]]` answers to both), `Setup.placed` has both. `BarContent.qml` picks by `Plugins.ownBar(name)` (a look with a bar slot: `PluginEntry`; else the program's value: `CustomEntry`).
- Settings › Plugins and `spectra plugin list` show what each has (`program`, `look`); Restart and Open log show for every plugin (`SettingsPlugins.qml`; Restart needs the plugin placed, or a running program that isn't Off).
- `spectra plugin check <dir>` (the Nix module runs it on every `src`/`package`): the manifest, the program's command when it is a path, the look's files and lint.

## Looks
- The lint (`qml/lint.rs`) is a guardrail against accidents, not a sandbox: a plugin runs in the shell's process and can do anything QML can. Never describe it as security.
- Window titles never reach a plugin (009): `PluginData.qml` reads a title only for Spectra's own windows' glyph. Keep new `Spectra` fields to what designs may already see.
- `run`/`stream` answer only the connection that asked (`ReplyTo`); never broadcast a plugin's output on the bus or in state.
- `import Spectra` resolves through `shell/modules/plugins/import/Spectra/qmldir` (`import qs.modules.plugins.api auto`): a plain `file://` copy of the API would create second singletons. The gallery and the probes run from another root and use `tools/gallery/plugin-import`. `PluginSlot.qml` keeps `import "api" as Api` so Quickshell scans that folder.
- A slot loads with `?rev=N` so a restart compiles the files again; errors are reported with the folder stripped.

## Live test
1. `nix develop -c cargo test -p spectra-plugins` (fake spawner: lines, backoff, stop, clicks, menu, notice; running programs; looks: registration, ops and calls; a program with a look, a failed look).
2. `nix develop -c tools/plugins-test/run.sh` (tools/sandbox, a real daemon, a fake stream module; about two minutes; notifications on on the sandbox's private bus, a fake `xdg-open` first in PATH) and `tools/plugins-test/process.sh` (the VPN running program against a fake nmcli, click, wheel, pick, an api 2 plugin incompatible, a crashing one backs off and notifies, restart, the exit kills its group; about 20 s).
3. `nix develop -c tools/plugins-qml-test/run.sh` (tools/sandbox: a daemon and a qs probe through the real loader: the sample, run/stream/log, a syntax error, a refused import, a restart after a fix) and `tools/plugins-qml-test/load.sh` (the whole shell on a headless sway with every combination placed; no QML errors) and `popouts.sh <outdir>` (real clicks through a virtual pointer: a look's popout, two programs' menus and picks, a look sending its program a message and showing the answer; look at the screenshots). All need a built spectra (`SPECTRA_BIN` or `$CARGO_TARGET_DIR/debug/spectra`).
4. Never run `docs/examples/vpn-ctl.sh` or `vpn-plugin.sh` against the real NetworkManager in a check: it brings connections up and down. Test it with a fake `nmcli` first in PATH.
5. `nix develop -c tools/gallery/render.sh <out> all Plugins,PluginsQml,Settings` and look at the PNGs (PluginsQml: the sample in all three slots, a broken plugin's placeholder; Settings: the `plugins`, `plugins-sharing` states).
Details: docs/running.md (plugins), docs/plugins/ (README.md the overview, program.md, look.md), docs/plugins/protocol.md, docs/protocol.md (`plugin`, `state.plugins`).

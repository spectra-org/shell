# spectra-plugins

The plugin system (184): one registry and one health model for every plugin, and tier 1, command modules (a script whose lines become a bar entry, like Waybar's `custom`). Tiers 2 (QML plugins in the bar, popout and widget slots) and 3 (process plugins) are registered and shown here but not loaded yet. Experimental.

## How it works now
- Config: `[[bar.custom]]` (the type is `spectra_core::model::CustomModule`; it lives in `[bar]` so a `custom:<name>` entry and its module sit together) and `[plugins.<name>]` (`enable`, `src`, `unsafe_imports`, `settings`; `config.rs`). Names: lowercase letters, digits and `-`, unique across both. Nix: `programs.spectra.shell.settings.bar.custom`, `programs.spectra.plugins.<name>`.
- Only placed modules run: one without a `custom:<name>` bar entry is registered as Off.
- A command module (`command/runner.rs`): `sh -c exec` in its own process group with `SPECTRA_PLUGIN=<name>`; `interval` runs it every `interval` s (30 s timeout, the last line counts), `stream` keeps it running and takes each line. Lines (`command/line.rs`): JSON (`text`, `alt`, `icon`, `tooltip`, `state`, `class`, `percentage`), plain text, or `{"version":N}`; a version above 1 stops it as Incompatible. A bad line keeps the last value and shows a warning.
- Failure (PE2): an exit, a timeout or a spawn error hides the module (`state.plugins.modules` loses it), and it restarts after 1, 5, 10, 30, 60 s (`health/backoff.rs`); a stream that ran 60 s or a good interval run resets the count. After the fifth it stops: one notice "Plugin <name> stopped" with Open log and Settings (`NoticeActions`; the press comes back as `NoticeInvoked`), `state.plugins.failing` (the Settings rail's red dot), the card in Settings › Plugins. `spectra plugin restart <name>` or the card's Restart starts it again.
- Logs (`log.rs`): `$XDG_STATE_HOME/spectra/plugins/<name>.log`, stderr and the runner's own lines, rotated once at 256 KiB; the last 5 lines go into `state.plugins.list[].tail`.
- Clicks and the menu (`command/actions.rs`): `on_click` … `on_scroll_down` run detached from the module, then the module runs again; `menu` runs a command whose JSON lines are rows (`label`, `sub`, `icon`, `checked`, `exec`); a pick runs the row's `exec` (kept in the daemon, never sent to the shell), then the module and the menu again.
- Privacy: `private = true` hides the entry's label and the popout's text while sharing (the shell decides, like every private value); Settings hides the reason and the log tail of a private module then.
- Shell: `shell/modules/plugins/Plugins.qml` (data, `act()`), `shell/designs/minimal/plugins/` (`CustomEntry` PG3, `CustomMenu` PW1), `settings/SettingsPlugins.qml`, the dot in `SettingsRail.qml`.

## Files
- `src/registry.rs`: every plugin's `PluginStatus` and value, and the one-notice rule. `src/run.rs`: the loop (registration, ops, notices). `src/feature.rs`: `PluginsFeature`.
- `src/health/`: `Report`, `Reporter`, `Backoff`. `src/log.rs`: `PluginLog`.
- `src/ports/spawn.rs`: `Spawner`, `Proc`; `src/adapters/shell.rs`: `ShellSpawner`.
- `src/command/`: the tier 1 runner, line and menu parsing, one-shot runs, actions.
- `src/tests/`: a fake spawner and paused-time tests.
- Example: `docs/examples/vpn-ctl.sh`. Live check: `tools/plugins-test/run.sh`. Gallery: Plugins, Settings (`plugins`, `plugins-sharing`).

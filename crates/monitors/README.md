# spectra-monitors

Monitor roles for the daemon: which monitor is main, comms or media, and the positional roles that follow from main. Every other feature and the shell name monitors through these roles or stable selectors, so the config survives port and cable changes.

## How it works now
- Input: the monitor list from `crates/hyprland` (`WindowsChanged` snapshot). Output: `RolesChanged` (`state.roles`), only when the resolved roles differ; nothing before the first snapshot.
- `[monitors] main` (a monitor spec; default the largest monitor), `comms` and `media` (a spec or a role; none by default). Positional roles follow from main: secondary, left-of-main, right-of-main, leftmost, rightmost.
- Monitor specs: a connector (`DP-3`), `make:`, `model:`, `serial:` (exact, any case), `desc:<start>`. Several matches: the leftmost. Selector parsing lives in `spectra_core::model::selector`, resolving here (`resolve.rs`).
- Runtime choices (`[monitors] widget_menu = true`, off by default): right-click a desktop widget, "Show on" picks its monitor; kept as a stable selector per widget in `$XDG_STATE_HOME/spectra/monitors.json` and published with the roles. Off: remembered picks are set aside (kept, not used) and each widget's `monitor` key applies. Also settable with `{"type":"widget_monitor",...}` on the socket.
- Dock layouts (166 DK2, `src/layouts.rs`, `src/layouts/keep.rs`): `[monitors] layouts` (default: on once a laptop panel, `eDP`/`LVDS`/`DSI`, was seen this run; a desktop is untouched). Each snapshot remembers which workspace is on which monitor under the set of connected monitors (key: their stable specs sorted, `serial:` else `desc:` else the connector; name: the external monitors' models, "Built-in" alone) in `/spectra/layouts.json` (written when the set changes, else at most once a minute, and on Flush). A known set of two or more monitors coming back while the daemon runs publishes `MoveWorkspaces` for the workspaces that exist and sit elsewhere (crates/hyprland moves them) and counts the restore in `state.layouts` (`restored`, `restored_seq`); the shell's pill (`shell/modules/layouts`, `shell/designs/minimal/layouts/`) says "Docked: layout '<name>' restored" for 3 s. Never on the run's first snapshot. `spectra monitors layouts` lists them, `--forget <name|key|all>` (`layout_forget`). Roles are config-only (`[monitors] main/comms/media`), so a layout has none to remember. The widgets' `single_monitor = "hide"` (weather, media, clock) hides them on a lone monitor; calendar and home keep their widget config in their own repos and do not have it yet.
- The roles reach the shell in the state and the state cache; widgets, the bar, the stats panel, the share indicator and the share picker read them.
- Shell: the map is `shell/designs/minimal/WidgetMonitorPick.qml`; placement rules in `shell/modules/placement/`.
- History: decisions 025 (roles main, comms, media), 032 (roles in the daemon), 120 (runtime choices, the "Show on" map) (docs/decisions/).

## Files
- `src/lib.rs`: `[monitors]` config, the picks file, the loop; `src/feature.rs`: the daemon feature
- `src/resolve.rs`: specs and roles against the monitor list
- `src/layouts.rs`: the dock layouts' plan (pure); `src/layouts/keep.rs`: on/off, `layouts.json`, `state.layouts`
- `shell/designs/minimal/WidgetMonitorPick.qml`; gallery page `RuntimeChoices`

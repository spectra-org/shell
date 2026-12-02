# spectra-monitors

Monitor roles for the daemon: which monitor is main, comms or media, and the positional roles that follow from main. Every other feature and the shell name monitors through these roles or stable selectors, so the config survives port and cable changes.

## How it works now
- Input: the monitor list from `crates/hyprland` (`WindowsChanged` snapshot). Output: `RolesChanged` (`state.roles`), only when the resolved roles differ; nothing before the first snapshot.
- `[monitors] main` (a monitor spec; default the largest monitor), `comms` and `media` (a spec or a role; none by default). Positional roles follow from main: secondary, left-of-main, right-of-main, leftmost, rightmost.
- Monitor specs: a connector (`DP-3`), `make:`, `model:`, `serial:` (exact, any case), `desc:<start>`. Several matches: the leftmost. Selector parsing lives in `spectra_core::model::selector`, resolving here (`resolve.rs`).
- Runtime choices (`[monitors] widget_menu = true`, off by default): right-click a desktop widget, "Show on" picks its monitor; kept as a stable selector per widget in `$XDG_STATE_HOME/spectra/monitors.json` and published with the roles. Off: remembered picks are set aside (kept, not used) and each widget's `monitor` key applies. Also settable with `{"type":"widget_monitor",...}` on the socket.
- The roles reach the shell in the state and the state cache; widgets, the bar, the stats panel, the share indicator and the share picker read them.
- Shell: the map is `shell/designs/minimal/WidgetMonitorPick.qml`; placement rules in `shell/modules/placement/`.
- History: decisions 025 (roles main, comms, media), 032 (roles in the daemon), 120 (runtime choices, the "Show on" map) (docs/decisions/).

## Files
- `src/lib.rs`: `[monitors]` config, the picks file, the loop; `src/feature.rs`: the daemon feature
- `src/resolve.rs`: specs and roles against the monitor list
- `shell/designs/minimal/WidgetMonitorPick.qml`; gallery page `RuntimeChoices`

# workspaces node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the workspaces node. Tier: experimental.

## Rules
- Window titles never enter workspaces@1 (009): a window is `{app, icon, focused}`; the contract's test pins that shape. The title is read only in `Node.qml`, through `AppSymbols`, for the shell's own windows.
- Only `Node.qml` imports `Quickshell.Hyprland` here; the view reads workspaces@1 only. Its other imports: `Spectra.Contracts`, `Spectra.Design`, `Spectra.Design.Minimal` (declared extras), never a relative path into shell/.
- `slots.js` stays pure: the gallery and `tools/displays-test` probes use it.
- `focus` is an `Item` property: the view's slot action is `focusSlot`.
- Checks never dispatch to the real Hyprland: the live test's nested one only (`hyprctl -i`).

## Live test
1. `nix develop -c cargo test -p spectra-contracts` and `-p spectra --test all graph` (the contract, its fakes, the view's design check).
2. `nix develop -c tools/router-test/load.sh`: the node runs, workspaces@1 live, its commands answer.
3. Gallery: `Workspaces`, `WorkspacesActive`, `Bar`, `ShareIndicator`, `SceneBarClose` (`GALLERY_SCALE=2`).
4. `nix develop -c tools/workspaces-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra): switches, click, wheel, special, a window's title kept back, `spectra graph`, the router's delay.
5. Per-monitor slots: `tools/displays-test/bar-monitors.sh`, `bar-active.sh` (nested).

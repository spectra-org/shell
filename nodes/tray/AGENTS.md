# tray node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the tray node. Tier: experimental.

## Rules
- Only this node imports `Quickshell.Services.SystemTray` (`Node.qml`, and `TrayPopout.qml` for the item's menu handle).
- Never publish tooltips or menu entries in `tray@1`: they carry track titles, file and account names.
- `groups.js`, `itemKeys.js`, `trayMatch.js`, `traySpread.js`, `menuSymbols.js` stay pure (no Quickshell): tools/tray-match-test runs the first three.
- Never click a real tray item in a check: fake items on a private session bus only (`tools/demo/tray.py`).

## Gotchas
- A view's state is a new object on every change: the entry rebuilds its icons only when `shape` (groups and keys) changes, and the menu resets on `arg` or `menu`, never on `item`.
- The software renderer draws no shader: tinted icons are blank there (`recolour = false` in nested checks).

## Live test
1. `nix develop -c cargo test -p spectra-contracts`, `nix develop -c tools/tray-match-test/run.sh`.
2. `nix develop -c tools/router-test/load.sh`: the tray node runs, tray@1 is live, its views load.
3. Gallery: `Tray`, `TrayMenu`, `TrayIcons`, `SceneTrayClose`.
4. `nix develop -c tools/tray-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra): fake items appear, activate, secondary, scroll, the menu, "Move to group", `spectra graph`.

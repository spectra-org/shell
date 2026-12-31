# bluetooth node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the bluetooth node. Tier: experimental.

## Rules
- Only this node imports Quickshell.Bluetooth; every consumer uses `Bluetooth {}` and `Pairing {}` (`shell/contracts/`).
- QML imports: `Spectra.Contracts` (and `Spectra.Design` plus its extras `Spectra.Design.Minimal` in the popout, declared in node.toml) only for Spectra types (never a relative path into shell/).
- `item.js` stays pure (tools/radios-test and the gallery use it).
- Never touch the real BlueZ in checks: a private system bus with `fake-radios` (crates/radios/examples), as tools/bluetooth-live-test does.

## Gotchas
- `found` keeps BlueZ's order among named devices: it varies between runs (the live test finds rows from the state).
- A popout with a field must keep itself open: the pair card's `asking()` calls the popout's `keep()` before it focuses the field.

## Live test
1. `nix develop -c cargo test -p spectra-contracts -p spectra-radios`.
2. `nix develop -c tools/router-test/load.sh`: the bluetooth and pairing nodes run, their contracts are live, commands reach both.
3. Gallery: `BluetoothPopout`, `StatusPill`, `Settings` (`GALLERY_CELLS=1`).
4. After touching this node, the pair card or the bar popout: `nix develop -c tools/bluetooth-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra and fake-radios): the bar item, the device list, disconnect and connect, a code confirmed, a PIN typed, the power switch, `spectra graph`.

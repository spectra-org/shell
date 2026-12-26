# spectra-radios

The radios module (166 AP1, BT1): airplane mode over rfkill and Bluetooth pairing through Spectra's own BlueZ agent, published as `state.radios`. Wi-Fi and Bluetooth themselves (networks, devices, connect, forget, power, discovery) are the shell's, through Quickshell's `Networking` and `Bluetooth` (`shell/modules/network`, `shell/modules/bluetooth`). On by default; quiet without /dev/rfkill.

## How it works now
- rfkill: /dev/rfkill (`SPECTRA_RFKILL` moves it) is read for every switch and its changes; `state.radios.wifi` and `.bluetooth` carry `present`, `soft` (blocked by software) and `hard` (a switch or the firmware). Without it `rfkill` is false and airplane mode is left out.
- Airplane mode (AP1): `{"type":"airplane","on":true|false}` (no `on`: toggle) or `spectra airplane on|off|toggle` soft-blocks or unblocks every radio (rfkill CHANGE_ALL). `airplane` comes on when every switch is soft-blocked (also by another tool or the RFKill key, and at the daemon's start) and off when none is. `{"type":"radio_block","radio":"wifi"|"bluetooth","blocked":false}` lifts one radio's block and leaves airplane mode on: a popout's Wi-Fi or Bluetooth switch during a flight (177 RA2).
- Pairing (BT1): `{"type":"bluetooth_pair","device":"/org/bluez/hci0/dev_…"}` pairs that device on a connection of its own that serves Spectra's agent (`org.bluez.Agent1`, KeyboardDisplay) only meanwhile; then Trusted and Connect(). `state.radios.pairing` = `{device, step, passkey, error}`, step `working`, `confirm` (does the device show `passkey`? `bluetooth_pair_reply` true/false), `display` (type `passkey` on the device), `failed` (BlueZ's error name, cleared after 6 s). One pairing at a time; a typed passkey or PIN is refused.
- Config `[radios]`: `enable` (true).
- The `radios` node (196, `nodes/radios`, `src/node.rs`): `radios@1` = `{rfkill, wifi, bluetooth}` (each `{present, soft, hard}`) from its own rfkill watch through `port::Backend`, and `block {radio, blocked}`. Started by the router when something needs it (the shell node does); independent of `[radios] enable`. Airplane mode and pairing are not in it yet.

## Files
- `src/run.rs`: the loop (rfkill → state and airplane mode, the shell's requests); `src/pairing.rs`: the pairing's steps.
- `src/port.rs`: the `Backend` port; `src/system.rs` its adapter: `src/rfkill/` (events, `dev.rs` the device), `src/bluez/` (pairing, `agent.rs` the agent).
- `src/feature.rs`: `RadiosFeature`; `src/node.rs`: the radios@1 node; `src/tests/` (`node.rs`: the node through a router, the contract suite); `examples/fake-radios.rs`: a fake NetworkManager, BlueZ and logind for live checks.
- `crates/spectra/src/cli/radios.rs`: `spectra airplane`.

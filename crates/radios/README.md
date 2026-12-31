# spectra-radios

The radios module (166 AP1, BT1, 197): airplane mode over rfkill, published as `state.radios`, and two daemon nodes: `radios@1` (rfkill) and `pairing@1` (Bluetooth pairing through Spectra's own BlueZ agent). Wi-Fi and Bluetooth themselves (networks, devices, connect, forget, power, discovery) are the QML nodes over Quickshell's `Networking` and `Bluetooth` (`nodes/network`, `nodes/bluetooth`). On by default; quiet without /dev/rfkill.

## How it works now
- rfkill: /dev/rfkill (`SPECTRA_RFKILL` moves it) is read for every switch and its changes; `state.radios.wifi` and `.bluetooth` carry `present`, `soft` (blocked by software) and `hard` (a switch or the firmware). Without it `rfkill` is false and airplane mode is left out.
- Airplane mode (AP1): `{"type":"airplane","on":true|false}` (no `on`: toggle) or `spectra airplane on|off|toggle` soft-blocks or unblocks every radio (rfkill CHANGE_ALL). `airplane` comes on when every switch is soft-blocked (also by another tool or the RFKill key, and at the daemon's start) and off when none is. `{"type":"radio_block","radio":"wifi"|"bluetooth","blocked":false}` lifts one radio's block and leaves airplane mode on: a popout's Wi-Fi or Bluetooth switch during a flight (177 RA2).
- Pairing (BT1, 197): the `pairing` node (`nodes/pairing`, `src/pairing/node.rs`), `pairing@1`: `pair {device}` pairs that BlueZ device on a connection of its own that serves Spectra's agent (`org.bluez.Agent1`, KeyboardDisplay) only meanwhile; then Trusted and Connect(). The state's `pairing` = `{device, step, passkey, error}`, step `working`, `confirm` (does the device show `passkey`? `answer {accept, pin: ""}`), `display` (type `passkey` on the device), `pin` (a legacy device's PIN, 1–16 characters: `answer {accept: true, pin}`), `passkey` (the code the device shows, up to six digits), `failed` (BlueZ's error name, cleared after 6 s); events `asked` and `ended`. One pairing at a time; `answer` false declines and cancels it (CancelPairing).
- Config `[radios]`: `enable` (true).
- The `radios` node (196, `nodes/radios`, `src/node.rs`): `radios@1` = `{rfkill, wifi, bluetooth, airplane}` (each radio `{present, soft, hard}`; airplane read-only, by the feature's rule) from its own rfkill watch through `port::Backend`, and `block {radio, blocked}`. Started by the router when something needs it (the shell node does); independent of `[radios] enable`, like the pairing node.

## Files
- `src/run.rs`: the loop (rfkill → state and airplane mode, the shell's requests); `src/pairing/`: the pairing's steps (`mod.rs`) and the pairing node (`node.rs`).
- `src/port.rs`: the `Backend` port; `src/system.rs` its adapter: `src/rfkill/` (events, `dev.rs` the device), `src/bluez/` (pairing, `agent.rs` the agent).
- `src/feature.rs`: `RadiosFeature`; `src/node.rs`: the radios@1 node; `src/tests/` (`node.rs`, `pairing.rs`: the nodes through a router, the contract suites); `examples/fake-radios/`: a fake NetworkManager, BlueZ (a keyboard that asks to confirm 482 915, a car kit that asks for the PIN 0000) and logind for live checks.
- `crates/spectra/src/cli/radios.rs`: `spectra airplane`.

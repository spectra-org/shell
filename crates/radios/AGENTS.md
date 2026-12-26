# radios: notes for agents
Read the root AGENTS.md first; this file adds the rules for radios. Tier: experimental.

## Rules
- A feature module: depends on `spectra-core`, and for its `radios@1` node (196) `spectra-router` and `spectra-contracts`, only among Spectra crates, plus `zbus` (the BlueZ agent), `rustix` (/dev/rfkill), anyhow, serde, schemars.
- Ports and adapters: the loop (`run.rs`, `pairing.rs`) knows only `port::Backend`; `system.rs` with `rfkill/` and `bluez/` is the adapter, the tests use a fake. Decisions go in the loop, never in the adapter.
- Wi-Fi passwords never pass through here (166): the shell hands them to NetworkManager through Quickshell. Nothing about networks or devices is stored.
- Never block the real radios in checks: `SPECTRA_RFKILL` moves /dev/rfkill (tools/sandbox points it at a missing path). Never pair, connect or power real Bluetooth devices: live checks point `DBUS_SYSTEM_BUS_ADDRESS` at a private dbus-daemon and serve `examples/fake-radios.rs` (it refuses to run without that variable).
- The agent is registered only while Spectra pairs, on the connection that calls Pair(): BlueZ asks the caller's agent, so the user's other agents keep working. Never `RequestDefaultAgent`.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- A network list is redrawn from a new state on every scan: keep its rows keyed (`radios/NetModel.qml`), or a typed password and the keyboard are lost. `tools/wifi-ui-test` checks it.
- `BarPopoutState.pin()` toggles; a card that wants to stay open calls `keep()`.
- The off-screen probes cannot see the compositor: a pinned popout whose focus grab starts in the same frame as its keyboard focus is cleared by Hyprland at once and closes. `tools/wifi-live-test/run.sh` drives the bar popout (hover- and click-opened) and Settings › Wi-Fi with a real pointer and keyboard on a nested Hyprland, up to the password reaching fake-radios.
- Airplane mode is a flag, not "everything blocked": it comes on when every rfkill switch is soft-blocked and goes off when none is; one radio turned back on (`radio_block`) leaves it on.
- A typed passkey or legacy PIN (RequestPasskey, RequestPinCode) is refused: the popout has no field for it; those devices fail to pair (logged).
- Declining the code sends `bluetooth_pair_reply` false, which also cancels the pairing (CancelPairing; an error there is ignored).

## Live test
1. `nix develop -c cargo test -p spectra-radios`.
2. In `tools/sandbox`: `dbus-daemon --config-file=<no servicedir> --print-address`, export `DBUS_SYSTEM_BUS_ADDRESS`, run `fake-radios`, the daemon and the shell; `spectra status` shows `state.radios`; the Bluetooth popout's "Pair" on the K380 shows 482 915, Pair finishes it.
. After touching the bar popout, its focus grab or the Wi-Fi cards: `nix develop -c tools/wifi-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra and fake-radios).
Details: docs/running.md (radios).

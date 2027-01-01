# radios node

Provides `radios@1` (docs/contracts/radios.md): the rfkill switches of Wi-Fi and Bluetooth, `block` to lift or set one radio's soft block and `set_airplane` to block or lift them all. Rust, linked into the daemon: `crates/radios/src/node.rs` (over the radios feature's `port::Backend`; its tests run the contract's provider suite against the fake port). Airplane mode is derived from rfkill by the radios feature's rule; `spectra airplane` still goes through the feature (`state.radios`, v1). Pairing is the pairing node's (`nodes/pairing`).

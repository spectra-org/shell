# radios node

Provides `radios@1` (docs/contracts/radios.md): the rfkill switches of Wi-Fi and Bluetooth, and `block` to lift or set one radio's soft block. Rust, linked into the daemon: `crates/radios/src/node.rs` (over the radios feature's `port::Backend`; its tests run the contract's provider suite against the fake port). Switching airplane mode stays the radios feature's (`state.radios`, `spectra airplane`); pairing is the pairing node's (`nodes/pairing`).

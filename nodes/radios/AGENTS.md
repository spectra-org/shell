# radios node: notes for agents
Read the root AGENTS.md first, then `crates/radios/AGENTS.md` (the node's code lives there, `src/node.rs`, and its rules hold). Tier: experimental.

## Rules
- Consumers use `Radios {}` (`shell/contracts/`): `block(radio, blocked)`, `setAirplane(on)`.
- Airplane mode is derived from rfkill by the feature's rule (`run::apply`); `set_airplane` only blocks or lifts every radio.
- Never the real rfkill in checks: tools/sandbox points `SPECTRA_RFKILL` at a missing path.

## Live test
1. `nix develop -c cargo test -p spectra-radios node` (the contract's suite).
2. `nix develop -c tools/router-test/load.sh`, then `tools/wifi-live-test/run.sh <out>`.

# pairing node: notes for agents
Read the root AGENTS.md first, then `crates/radios/AGENTS.md` (the node's code lives there, `src/pairing/node.rs`, and its rules hold). Tier: experimental.

## Rules
- Consumers use `Pairing {}` (`shell/contracts/`); the bluetooth node `needs` it because its popout asks it.
- Never the real BlueZ in checks: fake-radios on a private system bus (crates/radios/AGENTS.md).

## Live test
1. `nix develop -c cargo test -p spectra-radios pairing` (the contract's suite and the pairing's steps).
2. `nix develop -c tools/bluetooth-live-test/run.sh <out>`.

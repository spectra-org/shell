# brightness node: notes for agents
Read the root AGENTS.md first, then `crates/brightness/AGENTS.md` (the node's code lives there, `src/node.rs`, and its rules hold). Tier: experimental.

## Rules
- Consumers use `Brightness {}` (`shell/contracts/`). QML parameter order is the required fields first: `set(percent, monitor)`, `step(steps, monitor)`, `key(steps, focused)`.
- Never real ddcutil, brightnessctl, backlight or logind in checks (crates/brightness/AGENTS.md).

## Live test
1. `nix develop -c cargo test -p spectra-brightness node` (the contract's suite and the commands).
2. `nix develop -c tools/router-test/load.sh`, then `tools/brightness-live-test/run.sh`.

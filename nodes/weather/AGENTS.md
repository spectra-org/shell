# weather node: notes for agents
Read the root AGENTS.md first, then `crates/weather/AGENTS.md` (the node's code lives there, `src/node/`, and its rules hold). Tier: experimental.

## Rules
- The item is data only: its look is the design's (`look = "value"` is a hint). Never move drawing into the node.
- The `weather` fake of indicator@1 must stay what `items()` says for the gallery's weather (a test checks it).
- Never Open-Meteo or ip-api in checks: `[weather] enable = false` (the sandbox sets it).

## Live test
1. `nix develop -c cargo test -p spectra-weather node`.
2. `nix develop -c tools/router-test/load.sh`: the weather node runs, its item is in indicator@1.

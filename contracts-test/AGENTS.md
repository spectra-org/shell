# contracts-test: notes for agents
Read the root AGENTS.md and `contracts/AGENTS.md` first. Tier: experimental.

## Rules
- Depends on `spectra-contracts`, `spectra-router`, `spectra-core` (the runtime), anyhow and serde_json only.
- Only ever a `[dev-dependencies]` entry: production code never links it.
- 300 lines per file (199): split by concern into a folder, never mechanically.

## Live test
1. `nix develop -c cargo test -p spectra-contracts-test`.

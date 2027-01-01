# contracts-check: notes for agents
Read the root AGENTS.md and `contracts/AGENTS.md` first. Tier: experimental.

## Rules
- Depends on `spectra-contracts`, `spectra-router` and serde only.
- Reads text and returns problems; no I/O but what the caller passes in (the graph test reads the files).
- 300 lines per file (199): split by concern into a folder, never mechanically.

## Live test
1. `nix develop -c cargo test -p spectra-contracts-check`.

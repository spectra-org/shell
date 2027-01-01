# contracts-gen: notes for agents
Read the root AGENTS.md and `contracts/AGENTS.md` first. Tier: experimental.

## Rules
- Depends on `spectra-contracts`, `spectra-contracts-check` (the design overrides list), `spectra-router` and serde_json only.
- Every file it makes is listed in `files()`; a folder in `DIRS` holds generated files only (anything else there is stale). Generated QML carries no fake data: fakes go to `shell/contracts/fakes/`, which only the gallery and probes import (`tests/generated.rs` checks the shell and nodes never do).
- 300 lines per file (199): split by concern into a folder, never mechanically.

## Live test
1. `nix develop -c cargo test -p spectra-contracts-gen`.

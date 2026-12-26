# contracts: notes for agents
Read the root AGENTS.md first; this file adds the rules for the contracts. Tier: experimental.

## Rules
- Depends on `spectra-router` and `spectra-core` only. A contract is data: no I/O, no adapter, nothing about one provider.
- After changing a contract, its fakes or the generator run `tools/contracts/gen` and commit `contracts/*/schema.json`, `shell/contracts/` and `docs/contracts/` (`tests/generated.rs` fails until you do; treefmt leaves them alone).
- Never break a published major: add optional fields (with `#[serde(default)]`) or a new `<name>@2` folder.
- What a contract carries is what may leave its provider's process: never put window titles, track titles, file names or secrets in a state or an event (the privacy rules in the root AGENTS.md).
- Every contract has fakes with named scenarios; a scenario a design or probe needs goes here, not in a gallery page.

## Gotchas
- The QML parameter order is the Rust field order (`required` in the schema); renaming or reordering fields changes the generated QML signatures.
- State keys are never removed by patches: an optional field is `Option<T>` (null), never left out.
- A command's args stay inside qs when its provider is there too (`network@1 connect`'s password, 196); a result's `value` and `error` pass through the daemon, so never put a secret in them.

## Live test
1. `nix develop -c cargo test -p spectra-contracts`.
2. After `tools/contracts/gen`: a shell load check (tools/sandbox, `SPECTRA_LOCK_PREVIEW=1`, ~6 s) shows no QML error from `shell/contracts/`.

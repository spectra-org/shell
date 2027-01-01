# contracts: notes for agents
Read the root AGENTS.md first; this file adds the rules for the contracts. Tier: experimental.

## Rules
- Data only (199): depends on `spectra-router`, serde and schemars. A contract is data: no I/O, no adapter, nothing about one provider. Tooling goes in `contracts-gen` (generated files), `contracts-check` (static QML checks) or `contracts-test` (suite, fake providers), never here.
- After changing a contract, its fakes or the generator run `tools/contracts/gen` and commit `shell/contracts/` (with `fakes/`) and `docs/contracts/` (`contracts-gen/tests/generated.rs` fails until you do and removes stale files; treefmt leaves them alone). No schema file is committed: the router builds the schema from the types, `spectra graph schema <id>` prints it. The CI check of every fake against its schema is `contracts-test/tests/fakes.rs` plus the router's `check.rs` tests: nothing else is needed.
- A new contract: `<name>/mod.rs` + `fakes/`, `pub mod` and one `entry::<…>` line in `lib.rs` (`with_assets` when its fakes name files), then `tools/contracts/gen`.
- A fake icon or other blob is a file in `fakes/icons/`, named from the JSON as `"asset:<file>"` and listed in the contract's `FAKE_ASSETS`; never an inline data URL.
- Never break a published major: add optional fields (with `#[serde(default)]`) or a new `<name>@2` folder.
- What a contract carries is what may leave its provider's process: never put window titles, track titles, file names or secrets in a state or an event (the privacy rules in the root AGENTS.md).
- Every contract has fakes with named scenarios; a scenario a design or probe needs goes here, not in a gallery page.

## Gotchas
- The QML parameter order is the Rust field order (`required` in the schema); renaming or reordering fields changes the generated QML signatures.
- State keys are never removed by patches: an optional field is `Option<T>` (null), never left out.
- A command's args stay inside qs when its provider is there too (`network@1 connect`'s password, 196); a result's `value` and `error` pass through the daemon, so never put a secret in them.

## Live test
1. `nix develop -c cargo test -p spectra-contracts -p spectra-contracts-gen -p spectra-contracts-check -p spectra-contracts-test`.
2. After `tools/contracts/gen`: a shell load check (tools/sandbox, `SPECTRA_LOCK_PREVIEW=1`, ~6 s) shows no QML error from `shell/contracts/`.

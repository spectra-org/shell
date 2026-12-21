# fprintd: notes for agents
Read the root AGENTS.md first; this file adds the rules for fprintd. Tier: stable.

## Rules
- A shared library, not a feature: zbus only, no `spectra-core`, no state, no task. Listed in `SHARED_CRATES` (crates/spectra/tests/size_imports.rs).
- Never talk to the real fprintd in a test or check (the system bus is shared even in tools/sandbox). Calls are tested against the fake fprintd in `src/fake.rs` (feature `fake`, a dev-dependency of its users); here only names and errors are tested.
- A new method or property goes in with fprintd's exact D-Bus name (`#[zbus(name = …)]` where zbus's conversion differs, e.g. the dashed properties).

## Gotchas
- fprintd's properties have dashes (`num-enroll-stages`, `scan-type`): name them explicitly.
- `ListEnrolledFingers` answers `NoEnrolledPrints` (an error) when there are none.

## Live test
1. `nix develop -c cargo test -p spectra-fprintd -p spectra-lock -p spectra-fingerprint`.

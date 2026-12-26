# router: notes for agents
Read the root AGENTS.md first; this file adds the rules for the router. Tier: experimental.

## Rules
- Depends on `spectra-core` (the runtime) only among Spectra crates. Nothing in it is about one contract or one node: contracts live in `contracts/`, nodes in `nodes/` and the crates that link them (`crates/spectra/src/nodes.rs` lists the daemon's).
- v1 stays byte-for-byte as it is: a v2 `type` must never be a v1 one (`wire::tests::no_v2_type_is_a_v1_type`), and a v1 client that sends no v2 message never sees one.
- One task owns all state (`hub/state.rs`); peers only send `In` and read their outbox. Never block or await a consumer in the hub.
- Tests first: `src/hub/tests.rs` drives the router end to end through `Conn`s.

## Gotchas
- Patches never remove keys: a provider sends `null` for "none", and a full state must name every key.
- An observer (`subscribe` without `node`) starts nothing; only `needs` in node.toml files make nodes wanted.
- Registered but unwanted nodes are stopped at the next lifecycle pass (any peer leaving, a host joining, a reload).
- Schema checks run only with `debug_assertions`; release builds route unchecked.

## Live test
1. `nix develop -c cargo test -p spectra-router` and `cargo test -p spectra --test all router`.
2. In `tools/sandbox` with `SPECTRA_NODES=<repo>/nodes`: start `spectra daemon` (record `$!`), `spectra graph`, `spectra graph watch config@1`; kill only that `$!`.
Details: docs/running.md (graph), docs/protocol.md (Protocol v2).

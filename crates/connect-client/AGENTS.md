# crates/connect-client: notes for agents
Read the root AGENTS.md first; this file adds the rules for crates/connect-client. Tier: experimental.

## Rules
- The daemon's side of the connect app (170). Depends on `spectra-core` plus `spectra-connect-core` and the kit (`spectra-servicekit`, no runtime) only.
- **Privacy:** the daemon is a `host`: never ask the service for SMS (conversations, messages, send_sms), never put a message, number or contact into `state.connect`, a notice or the log. Device names, charge and network are fine.
- The phone's command lines (`Command::command`) stay out of the state: the shell runs a command by its key.
- A feature crate: `src/feature.rs` implements `spectra_core::feature::Feature`; the daemon names it only in `crates/spectra/src/features.rs`.
- **Unreleased dependency:** `spectra-connect-core` is a git dependency on the local connect repo's `window` branch (Nix: the flake input `connect`, `nix/workspace.nix`) until the connect repo has a tag; then it becomes `git = "https://github.com/spectra-org/connect", tag = "v<x.y.z>"` (here and in crates/spectra) and `tools/release bump shell phone <tag>` moves it after that.

## Gotchas
- Close a fake service's socket only after reading the daemon's `hello`: closing with unread data resets the connection and the client never reads what was written (a `bye` gets lost).
- `last_seen_ms` and `last_charge` come from the connect service (its `devices.json`); 0/none for a device it never saw in reach.
- Socket: `<SPECTRA_SOCKET>-connect` when SPECTRA_SOCKET is set; binary: SPECTRA_CONNECT, else beside the daemon, else PATH.

## Live test
1. `cargo test -p spectra-connect-client` (a fake service socket).
2. Inside `tools/sandbox`: the connect repo's fake kdeconnectd on the sandbox's private bus, `SPECTRA_CONNECT` to a build of `spectra-connect`, a daemon on the sandbox's socket; `spectra status` shows `state.connect` with the fake phone. Never against the user's kdeconnectd or a real phone (the connect repo's AGENTS.md).
Details: docs/running.md (connect).

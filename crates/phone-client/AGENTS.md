# crates/phone-client: notes for agents
Read the root AGENTS.md first; this file adds the rules for crates/phone-client. Tier: experimental.

## Rules
- The daemon's side of the phone app (170). Depends on `spectra-core` plus `spectra-phone-core` and the kit (`spectra-servicekit`, no runtime) only.
- **Privacy:** the daemon is a `host`: never ask the service for SMS (conversations, messages, send_sms), never put a message, number or contact into `state.phone`, a notice or the log. Device names, charge and network are fine.
- The phone's command lines (`Command::command`) stay out of the state: the shell runs a command by its key.
- A feature crate: `src/feature.rs` implements `spectra_core::feature::Feature`; the daemon names it only in `crates/spectra/src/features.rs`.
- **Unreleased dependency:** `spectra-phone-core` is a path dependency on the phone repo's `window` worktree (`.worktrees/phone-window` beside the repos) until the phone repo has a tag; then it becomes `git = "https://github.com/spectra-org/phone", tag = "v<x.y.z>"` (here and in crates/spectra) and `tools/release bump shell phone <tag>` moves it after that.

## Gotchas
- Close a fake service's socket only after reading the daemon's `hello`: closing with unread data resets the connection and the client never reads what was written (a `bye` gets lost).
- `last_seen_ms` is only what this daemon saw (0 after a restart while the phone is away).
- Socket: `<SPECTRA_SOCKET>-phone` when SPECTRA_SOCKET is set; binary: SPECTRA_PHONE, else beside the daemon, else PATH.

## Live test
1. `cargo test -p spectra-phone-client` (a fake service socket).
2. Inside `tools/sandbox`: the phone repo's fake kdeconnectd on the sandbox's private bus, `SPECTRA_PHONE` to a build of `spectra-phone`, a daemon on the sandbox's socket; `spectra status` shows `state.phone` with the fake phone. Never against the user's kdeconnectd or a real phone (the phone repo's AGENTS.md).
Details: docs/running.md (phone).

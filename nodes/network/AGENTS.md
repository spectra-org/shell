# network node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the network node. Tier: experimental.

## Rules
- Only this node imports Quickshell.Networking; every consumer uses `Network {}` (`shell/contracts/`).
- QML imports: `Spectra.Contracts` (and `Spectra.Design` plus its extras `Spectra.Design.Minimal` in the popout, declared in node.toml) only for Spectra types (never a relative path into shell/: a file:// copy would make second singletons).
- The password goes from the `connect` command straight to NetworkManager (connectWithPsk): never to the daemon, a file, a log or the state.
- Never touch the real NetworkManager in checks: tools/sandbox with a private system bus and `fake-radios` (crates/radios/examples), as in docs/running.md (radios).

## Live test
1. `nix develop -c cargo test -p spectra-contracts -p spectra-contracts-test` (the contract and its fakes).
2. tools/sandbox, `SPECTRA_NODES=<repo>/nodes`, a private system bus with `cargo run -p spectra-radios --example fake-radios`: `spectra shell` with `SPECTRA_LOCK_PREVIEW=1`; `spectra graph` shows `network` running and `network@1` live; `spectra graph watch network@1` shows the fake networks.

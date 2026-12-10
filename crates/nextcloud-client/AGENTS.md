# crates/nextcloud-client: notes for agents
Read the root AGENTS.md first; this file adds the rules for crates/nextcloud-client. Tier: experimental.

## Rules
- The daemon's side of the nextcloud app (174): keeps the sync service running while the app is on (installed unless its config sets `enable`; a missing binary: logged once, nothing more), publishes `state.nextcloud` and opens the app's window on the client message `nextcloud` `sign_in` (the welcome's step, the bar's Sign in). Depends on `spectra-core` plus `spectra-nextcloud-core` and the kit (`spectra-servicekit`, no runtime) only.
- **Privacy:** `state.nextcloud` is counts and states only (`NextcloudInfo::of`): no folder or file names, paths, server, user or sign-in URL ever reach the daemon. The bar entry reads those from the service itself (`shell/modules/nextcloud`), and hides them while `privacy.nextcloud` holds (the sharing preset).
- **Never a browser or a window by itself (174):** the window opens only on a client's `sign_in`, which comes from a press. Never from a state change, a timer or a start.
- A feature crate: `src/feature.rs` implements `spectra_core::feature::Feature`; the daemon names it only in `crates/spectra/src/features.rs`.
- Updates (108): a service of another build or protocol version is sent `quit` and started again from our binary, once per mismatch (its hello carries no exe: another build id counts as another install).

## Gotchas
- Temporary pins (174): `spectra-nextcloud-core` is a git dependency on the local checkout's `sync` branch, and the kit is patched to its `nextcloud` branch (root Cargo.toml); the flake inputs `nextcloud` and `kit` match, `nix/workspace.nix` patches the local URL. Both go when nextcloud and the kit are tagged.
- `state.nextcloud` is `null` while the app is off: the welcome's Nextcloud step shows only once it is there.
- Socket: `<SPECTRA_SOCKET>-nextcloud` when SPECTRA_SOCKET is set; binary: SPECTRA_NEXTCLOUD, else beside the daemon, else PATH.

## Live test
1. `cargo test -p spectra-nextcloud-client`.
2. Inside `tools/sandbox`: a temp daemon with the service binary beside it, `SPECTRA_NEXTCLOUD_CONFIG` pointing at a test toml with one folder pair in a temp dir and `SPECTRA_NEXTCLOUDCMD` at a fake; never the user's Nextcloud, folders, keyring or `spectra-nextcloud login` for real.
3. `spectra status`: `state.nextcloud` with counts; `{"type":"nextcloud","op":"sign_in"}` starts `spectra-nextcloud app open` (its log: `nextcloud/app-open.log` in the state dir).
Details: docs/running.md (nextcloud).

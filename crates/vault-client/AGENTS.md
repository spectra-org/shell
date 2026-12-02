# crates/vault-client: notes for agents
Read the root AGENTS.md first; this file adds the rules for crates/vault-client. Tier: stable.

## Rules
- The daemon's side of the vault (105): starts `spectra-vault` at daemon start while the vault is on (not with `SPECTRA_VAULT_AUTOSTART=0`, home-manager `programs.spectra.vault.autostart = false`; the unit is also wanted by graphical-session.target) and keeps it running; a `bye` (`spectra-vault quit`) holds until a service answers again.
- Client "spectra" gets `hello`/`bye` only, never the vault's state. Keep the line parse type-only (`#[serde(tag = "type")]`, other fields unread); never log a line.
- Depends on `spectra-core` plus `spectra-vault-core` and the kit (`spectra-servicekit`, no runtime) only. No secret, item, account name or URI ever enters the daemon.
- A feature crate: `src/feature.rs` implements `spectra_core::feature::Feature`; the daemon names it only in `crates/spectra/src/features.rs`.

## Gotchas
- Unlike the other clients it has no build check (108): the vault unit restarts once on `home-manager switch` instead, and a service of another install is left running.
- Socket: `<SPECTRA_SOCKET>-vault` when SPECTRA_SOCKET is set; binary: SPECTRA_VAULT, else beside the daemon, else PATH. Spawn backs off 1 s → 60 s.
- The service waits for the keyring unlock without a prompt (111); starting it early is the point of this crate.

## Live test
1. `cargo test -p spectra-vault-client`.
2. A temp daemon (temp SPECTRA_SOCKET, SPECTRA_CONFIG, XDG_STATE_HOME, short XDG_RUNTIME_DIR, fake Hyprland sockets) under dbus-run-session, SPECTRA_VAULT to a copied build, a temp SPECTRA_VAULT_CONFIG.
3. The vault socket appears beside the temp SPECTRA_SOCKET; `SPECTRA_VAULT_AUTOSTART=0`: it does not. Never the user's vault, Bitwarden or keyring.
Details: docs/running.md (vault).

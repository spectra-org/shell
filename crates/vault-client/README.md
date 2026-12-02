# spectra-vault-client

The Spectra daemon's side of the vault ([vault](https://github.com/spectra-org/vault)): starts `spectra-vault` at daemon start while the vault is on and keeps it running, so the keyring unlock and the passkey key are there from the session's start, not only on first use. Nothing of the vault passes through it.

## How it works now

- A daemon feature (`VaultFeature` in `src/feature.rs`, listed in `crates/spectra/src/features.rs`): reads the vault config (`SPECTRA_VAULT_CONFIG`, vault.toml, else `[vault]`) only for `enable`; wanted where the vault is installed unless the config sets `enable`, and not with `SPECTRA_VAULT_AUTOSTART=0` (home-manager `programs.spectra.vault.autostart = false`).
- Connects to the service socket (`spectra-vault.sock` beside the others, else `vault/service.sock` in the state dir); none answers: starts `spectra-vault serve` (spawn, or the `spectra-vault` unit with `SPECTRA_SERVICES=systemd`; the unit is also wanted by graphical-session.target), backing off from 1 s to 60 s.
- Says `hello` as client "spectra"; the service sends that client no state and no events, only `hello` and `bye`. Lines are parsed for their `type` only, every other field skipped unread.
- A `bye` (`spectra-vault quit`) holds: no new start until a service answers again.
- No build check here: a changed vault unit restarts once on `home-manager switch` (108).
- History: decisions 105 (the vault), 111 (the keyring unlock it waits for) (docs/decisions/).

## Files

- `src/lib.rs`: the loop (`run`), the type-only line parse.
- `src/feature.rs`: the daemon feature, `SPECTRA_VAULT_AUTOSTART`, socket, spawn.
- `src/tests.rs`: start at daemon start, quit hold, off does nothing, lines read for their kind only.

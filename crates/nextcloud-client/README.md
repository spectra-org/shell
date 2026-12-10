# spectra-nextcloud-client

The Spectra daemon's side of the nextcloud app ([nextcloud](https://github.com/spectra-org/nextcloud), decision 174): one client of the sync service among the shell's bar entry, the app's window, Files and the CLI. It keeps the service running while the app is on, publishes `state.nextcloud` (counts and states, never names) and opens the app's window when a client asks.

## How it works now

- A daemon feature (`NextcloudFeature` in `src/feature.rs`, listed in `crates/spectra/src/features.rs`): reads the nextcloud config as the service does (`SPECTRA_NEXTCLOUD_CONFIG`, nextcloud.toml, else `[nextcloud]`); on where `spectra-nextcloud` is installed unless the config sets `enable`. Off: nothing starts and `state.nextcloud` stays `null`.
- Connects to the service socket (`spectra-nextcloud.sock` beside the others, else `nextcloud/service.sock` in the state dir); none answers: starts `spectra-nextcloud serve` (through its systemd unit when one owns it), backing off from 1 s to 30 s. A missing binary is logged once. A `bye` (`spectra-nextcloud quit`) holds until a service answers again.
- Says `hello` as client `spectra`, mirrors each `state` as `state.nextcloud`: `{connected, sync, state, account, signed_in, signing_in, folders, paused, conflicts, errors, last_sync}` (`state`: idle, paused, pending, syncing, conflict, error, signin). While none answers: the same with `connected` false and zeros.
- `{"type":"nextcloud","op":"sign_in"}` from any client (the welcome's step, the bar popout's Sign in) runs `spectra-nextcloud app open` detached; the sign-in itself starts in that window on the user's press.
- Registers the setting `privacy.nextcloud` (the sharing preset holds it during a share): the bar popout hides folder names, the account and the server.
- Replaces a service of another build or protocol version (108) once per mismatch.

## Files

- `src/lib.rs`: the loop (`run`), starts, the window.
- `src/info.rs`: `NextcloudInfo` (the summary) and `NextcloudPart` (`state.nextcloud`, `null` while off).
- `src/feature.rs`: the daemon feature, config, socket, spawn, the privacy setting.
- `src/tests.rs`: the summary names nothing, mirroring, off, a missing binary, the quit hold, sign_in.

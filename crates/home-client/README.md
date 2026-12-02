# spectra-home-client

The Spectra daemon's side of the home app ([home](https://github.com/spectra-org/home)): keeps `spectra-home` running while home is on and tells it Spectra's modes, so `[react]` (lights on a share, a lock, a game) works even without the shell.

## How it works now

- A daemon feature (`HomeFeature` in `src/feature.rs`, listed in `crates/spectra/src/features.rs`): reads the home config as the service does (`SPECTRA_HOME_CONFIG`, home.toml, else `[home]`), merges the app's accounts, and wants the service where the app is installed unless the config sets `enable`, also with no account (the Accounts page needs the service to add the first one).
- Connects to the service socket (`spectra-home.sock` beside the others, else `home/service.sock` in the state dir); none answers: starts `spectra-home serve`, backing off from 1 s to 60 s.
- Says `hello`, then `host` with the current modes (sharing, lock, gaming...) and again on every change. It reads nothing back but `hello` and `bye`: no HA data or token passes the daemon, and nothing is published on the bus.
- A `bye` (`spectra-home quit`) holds: no new start until a service answers again.
- Replaces a service of another install, build or protocol version (108): sends `quit` and starts one from its own binary, once per mismatch.
- History: decisions 088 (Home Assistant), 106 (on with no account), 108 (stale builds) (docs/decisions/).

## Files

- `src/lib.rs`: the loop (`run`), `host`.
- `src/feature.rs`: the daemon feature, config, socket, spawn.
- `src/tests.rs`: start then modes, quit hold, off does nothing, restart of another install, against a fake service socket.

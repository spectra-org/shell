# spectra-calendar-client

The Spectra daemon's side of the calendar app ([calendar](https://github.com/spectra-org/calendar)): one client of the calendar service among the shell, the window and the CLI. It keeps the service running while the calendar is on, tells it when a screen is shared, and publishes `state.calendar` (never events) for the widget's placement.

## How it works now

- A daemon feature (`CalendarFeature` in `src/feature.rs`, listed in `crates/spectra/src/features.rs`): reads the calendar config as the service does (`SPECTRA_CALENDAR_CONFIG`, calendar.toml, else `[calendar]`), merges the app's accounts (`accounts::effective_in`), turns it on where the app is installed unless the config sets `enable`.
- Connects to the service socket (`spectra-calendar.sock` beside the others, else `calendar/service.sock` in the state dir); none answers: starts `spectra-calendar serve`, backing off from 1 s to 30 s, also with no account yet. A missing binary is logged once and the calendar stays off.
- A `bye` (`spectra-calendar quit`) holds: no new start until a service answers again.
- Says `hello` and `host` (sharing), then mirrors each `state` into `state.calendar` after `CalendarInfo::for_host` (no server addresses, sign-in or test), with the widget's `monitors` and `follow_targets` resolved from Spectra's roles; while none answers it publishes what the config says.
- Sends `host` again whenever the sharing mode or the share hold changes.
- Replaces a service of another install, build or protocol version (108): sends `quit` (held deletes go out first) and starts one from its own binary; `Once` acts once per mismatch.
- History: decisions 067 (the calendar), 090 (its own app; this crate replaced the daemon's built-in calendar), 106 (accounts in the app), 108 (stale builds) (docs/decisions/).

## Files

- `src/lib.rs`: the loop (`run`), the view, `wanted`, `host`.
- `src/feature.rs`: the daemon feature, config, socket, spawn.
- `src/tests.rs`: mirroring and shares, starts (also with no account, once when missing), quit hold, restart of another install, against a fake service socket.

# crates/calendar-client: notes for agents
Read the root AGENTS.md first; this file adds the rules for crates/calendar-client. Tier: stable.

## Rules
- The daemon's side of the calendar app (090): keeps the service running while the calendar is on (a missing binary: logged once, no calendar), sends the share privacy (`host`), mirrors its state (never events) into `state.calendar` with the widget's `monitors`/`follow_targets` resolved. Depends on `spectra-core` plus `spectra-calendar-core` and the kit (`spectra-servicekit`, no runtime) only.
- Events never pass through here: the shell's calendar module talks to the service itself (`CalendarLink`). Every `state` goes through `CalendarInfo::for_host` (no addresses, sign-in, test) before it is published.
- A feature crate: `src/feature.rs` implements `spectra_core::feature::Feature`; the daemon names it only in `crates/spectra/src/features.rs`.
- Updates (108): a service of another install, build or protocol version is sent `quit` and started again from our binary, once per mismatch.

## Gotchas
- It starts the service with no account too (on where installed unless the config sets `enable`); the widget hides without an account.
- A `bye` stops new starts until a service answers again; a `bye` it asked for (restart for another build) does not.
- Socket: `<SPECTRA_SOCKET>-calendar` when SPECTRA_SOCKET is set; binary: SPECTRA_CALENDAR, else beside the daemon, else PATH. Shared CARGO_TARGET_DIR: copy the built binaries out first, other worktrees overwrite them.
- The shell also starts the service after ~4 s when none answers.

## Live test
1. `cargo test -p spectra-calendar-client`.
2. A temp daemon (temp SPECTRA_SOCKET, SPECTRA_CONFIG, XDG_STATE_HOME, short XDG_RUNTIME_DIR, fake Hyprland sockets) under dbus-run-session, the service copied beside it, an account on a local radicale with `password_file`; never the user's Nextcloud, keyring or `spectra calendar login/logout` for real.
3. `spectra status`: `state.calendar` with monitors and no account addresses; `spectra mode sharing on` and the service's views go busy/hidden.
Details: docs/running.md (calendar).

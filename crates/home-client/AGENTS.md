# crates/home-client: notes for agents
Read the root AGENTS.md first; this file adds the rules for crates/home-client. Tier: stable.

## Rules
- The daemon's side of the home app (088): keeps `spectra-home` running while home is on and sends it the modes (`host`) for `[react]`. Depends on `spectra-core` plus `spectra-home-core` and the kit (`spectra-servicekit`, no runtime) only; nothing else of home passes the daemon (no HA data, entities, tokens, no `state.home`).
- Keep it one-way: modes out, only `hello`/`bye` read back. A new need for home data in Spectra goes to the shell's `HomeLink`, not here.
- A feature crate: `src/feature.rs` implements `spectra_core::feature::Feature`; the daemon names it only in `crates/spectra/src/features.rs`.
- Updates (108): a service of another install, build or protocol version is sent `quit` and started again from our binary, once per mismatch.

## Gotchas
- Wanted with no account too (the app's Accounts page needs the service); off: the feature does nothing at all.
- A `bye` stops new starts until a service answers again; a `bye` it asked for (restart for another build) does not.
- The first mode report after a service start is `[react]`'s baseline: the service acts only on later changes.
- Socket: `<SPECTRA_SOCKET>-home` when SPECTRA_SOCKET is set; binary: SPECTRA_HOME, else beside the daemon, else PATH. Spawn backs off 1 s → 60 s.

## Live test
1. `cargo test -p spectra-home-client`.
2. A temp daemon (temp SPECTRA_SOCKET, SPECTRA_CONFIG, XDG_STATE_HOME, short XDG_RUNTIME_DIR, fake Hyprland sockets) under dbus-run-session with SPECTRA_HOME to a copied build and a local HA (or none: the service runs without an account).
3. With a `[react] sharing` rule on the local HA, `spectra mode sharing on|off` runs its call (the HA's state changes); never the user's HA or keyring.
Details: docs/running.md (home).

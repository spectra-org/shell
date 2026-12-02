# crates/music-client: notes for agents
Read the root AGENTS.md first; this file adds the rules for crates/music-client. Tier: stable.

## Rules
- The daemon's side of the music app (083): keeps the service running, mirrors its state into `state.music` (widget monitors filled in), sends the share privacy (`host`). Depends on `spectra-core` plus `spectra-music-core` (the protocol) and the kit (`spectra-servicekit`, no runtime) only; the shell reaches the music app only through music-core (another repo, 145).
- **Privacy:** track titles, artists and album art never reach the daemon: every `state` from the service goes through `MusicInfo::for_host` before it is published (the track keeps only duration and media kind). Never publish or log a raw service state; new private fields in `MusicInfo` must be stripped in `for_host` (music-core `model/host.rs`).
- Nothing secret passes here; the shell's music module talks to the service itself (`MusicLink`).
- A feature crate: `src/feature.rs` implements `spectra_core::feature::Feature`; the daemon names it only in `crates/spectra/src/features.rs`.
- Updates (108): a service of another install (another store path, the dev checkout) or protocol version is replaced by a take-over (playback goes on), once per mismatch.

## Gotchas
- Wanted is the config's `enable` after the installed rule (on where `spectra-music` is installed unless the config sets `enable`); it starts the service with no account too.
- A `bye` (`spectra-music quit`) stops new starts until any service answers again (the app or shell started it).
- Socket: `<SPECTRA_SOCKET>-music` when SPECTRA_SOCKET is set, so a temp daemon never meets the user's service; binary: SPECTRA_MUSIC, else beside the daemon, else PATH.
- Spawn backs off 1 s → 30 s; polls every 100 ms in the first 5 s after a start, then every second.

## Live test
1. `cargo test -p spectra-music-client`.
2. A temp daemon (temp SPECTRA_SOCKET, SPECTRA_CONFIG, XDG_STATE_HOME, short XDG_RUNTIME_DIR, fake Hyprland socat sockets) under dbus-run-session with SPECTRA_MUSIC to a copied build; never the user's service (never `spectra-music quit|restart|toggle` on it).
3. `spectra status`: `state.music` has monitors and no track text.
Details: docs/running.md (music).

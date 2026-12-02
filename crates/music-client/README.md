# spectra-music-client

The Spectra daemon's side of the music app ([music](https://github.com/spectra-org/music)): one client of the music service among the app, the shell and the CLI. It keeps the service running while music is on, tells it when a screen is shared, and publishes `state.music` for the shell's widget placement.

## How it works now

- A daemon feature (`MusicFeature` in `src/feature.rs`, listed in `crates/spectra/src/features.rs`): reads the music config as the service does (`SPECTRA_MUSIC_CONFIG`, music.toml, else `[music]`), turns it on where the app is installed unless the config sets `enable` (`spectra_servicekit::installed`).
- Connects to the service socket (`spectra-music.sock` beside the others, else `music/service.sock` in the state dir); none answers: starts `spectra-music serve` (spawn or the systemd unit, via music-core `launch`), backing off from 1 s to 30 s. Also with no account yet.
- A `bye` (`spectra-music quit`) holds: no new start until a service answers again.
- Says `hello`, then mirrors the service's `state` into `Event::MusicInfoChanged` (`state.music`) after `MusicInfo::for_host` (no track text, ids, covers or library names), with the widget's `monitors` resolved from Spectra's roles; while the service is absent it publishes a fallback from the config (status "connecting" or "off").
- Sends `host` (sharing on or off) whenever the sharing mode or the share hold changes.
- Replaces a service of another install or protocol version (108; also a rebuild with `player_handover = "build"`): starts a new `spectra-music serve --take-over` that takes over and plays on; `Once` acts only once per mismatch (a new service that differs too is left as it is).
- History: decisions 083 (music as its own app; the daemon a client), 108 (stale builds) (docs/decisions/).

## Files

- `src/lib.rs`: the loop (`run`), the view, `fallback`, `replace`.
- `src/feature.rs`: the daemon feature, config, socket, spawn.
- `src/tests.rs`: mirroring and shares, starts, quit hold, take-over, against a fake service socket.

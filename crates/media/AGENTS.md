# media: notes for agents
Read the root AGENTS.md first; this file adds the rules for media. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only (plus anyhow, serde, schemars); no other Spectra crate.
- Privacy: track titles, artists and album art never go to the daemon; MPRIS stays in the shell. The daemon's `state.music` (from crates/music-client) keeps only duration and media kind.
- Never control real media players (play, pause, seek, volume) in checks; MPRIS tests use a fake player on a private bus (`dbus-run-session`, display variables unset).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- Every player shows the seek bar; without an MPRIS length it is empty and has no times (Zen/Firefox pages without a media session position).
- Zen answers Position 0 and drops `mpris:length` on later Metadata updates; `PlayerClock` works around it. `SPECTRA_MEDIA_DEBUG=1` logs it.
- The "Playing in" row focuses the player's window: Raise, then `focus_app` by the D-Bus pid (test `tools/media-clock-test/focus.sh`, needs target/debug/spectra or SPECTRA_BIN).
- `position = "center"` cannot dock (config error). Docked widgets never follow.
- `SPECTRA_PLACEMENT_DEBUG=1` logs follow placements; a covered widget with no free monitor stays where it last was.
- One skeleton for every player: check it on the gallery page MediaSkeleton (overlay + verdict).

## Live test
1. `nix develop -c cargo test -p spectra-media`.
2. `nix develop -c tools/media-clock-test/run.sh` (fake MPRIS, private bus); `nix develop -c tools/stream-test/run.sh`; `nix develop -c tools/placement-test/run.sh`.
3. `nix develop -c tools/gallery/render.sh <out> all MediaSwitch,MediaWidget,MediaSkeleton` and look at the PNGs.
Details: docs/running.md (media, docked widgets, widgets follow, runtime choices).

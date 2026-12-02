# sharing: notes for agents
Read the root AGENTS.md first; this file adds the rules for sharing. Tier: stable.

## Rules
- A feature crate: depends on `spectra-core` only among Spectra crates (plus `serde_json`, to read `pw-dump`); never on another feature crate.
- Window titles never reach this crate (009): a window share arrives as an address from `crates/hyprland`. Debug lines and logs carry targets only (monitor, workspace names, addresses).
- `pw-dump` is read-only: one dump, then it exits. Read only the node and client props it needs.
- Never start a real share in checks; `spectra mode sharing on` against a temp-socket daemon is fine.
- Privacy while sharing is a feature's own rule; new private things must hide on `state.sharing` / `ShareExposure` too.

## Gotchas
- Hyprland 0.57 posts "stopped" after 500 ms without frames (a still screen); only a gone portal stream ends a share. Do not end a share on the stop event alone.
- Switching a share to another window: Hyprland names the new window only with its first frame, so a still window looks stopped until then.
- The stream count runs only while a stop waits; a share sending frames costs nothing.
- `OwnCapture` marks a monitor (or a window address, lower case without `0x`) as Spectra's own for a short time; a screencast in that window is not a share.
- Webcams are `Video/Source` too and never count; only xdph's streams do (node name, media name or the client binary say xdph).
- The hold (`ShareHold`) is sticky: it grows with every share-on and clears only when all shares are off for `hide_delay_ms`.

## Live test
1. `nix develop -c cargo test -p spectra-sharing`; `nix develop -c tools/share-test/run.sh` (the shell's scope rules, off-screen).
2. Daemon on a temp `SPECTRA_SOCKET` with a temp `SPECTRA_CONFIG` and `XDG_STATE_HOME` (check config from the root AGENTS.md): `spectra mode sharing on`, `spectra status`, then `spectra mode sharing auto`.
3. `nix develop -c tools/gallery/render.sh <out> all ShareIndicator` and look at the chip, tab, bar and frame.
Details: docs/running.md (share indicator).

# osd: notes for agents
Read the root AGENTS.md first; this file adds the rules for osd. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only (plus anyhow, serde, schemars); no other Spectra crate. Brightness values come over the bus from crates/brightness, volume from the shell.
- The daemon only resolves where and when; values reach the OSD as `level@1` from their nodes (nodes/audio, nodes/brightness), never read here or by the OSD module.
- Never change real volume, mute, brightness or the default audio output in checks; never run ddcutil/brightnessctl on real hardware (`[brightness] enable = false` in check configs).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- The OSD sits on the right edge, so `orientation = "auto"` means a column.
- The hover strip only exists on free right edges: a right edge shared with another monitor has none, and none over fullscreen windows.
- A monitor spec that matches nothing falls back to the focused monitor, not to none.
- Mode views use the `ModeView` shared with media and weather (`normal`/`hidden`).

## Live test
1. `nix develop -c cargo test -p spectra-osd`.
2. `nix develop -c tools/gallery/render.sh <out> all Osd,OsdDrawer` and look at the PNGs.
3. Shell load check on a temp socket/config/state with `SPECTRA_LOCK_PREVIEW=1` and `[brightness] enable = false`, ~6 s; no QML errors.
Details: docs/running.md (osd, osd/brightness, volume keys).

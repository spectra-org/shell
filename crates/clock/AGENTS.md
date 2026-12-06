# clock: notes for agents
Read the root AGENTS.md first; this file adds the rules for clock. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only (plus anyhow, serde, schemars); no other Spectra crate.
- The daemon only resolves where and when (monitors, follow targets, modes); the time, the drift and the move to another monitor are the shell's (`shell/modules/clock`, DesktopWidget and Placement).
- The face is the lock's (`LockEntry` clock and date, `large`): change the lock's look and both follow; never give the big clock its own sizes.
- The drift path is pure JS (`shell/modules/clock/drift.js`), tested by `tools/drift-test`; keep it a few px a minute and no timer faster than the minute.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- Off by default (`[clock.widget] enable`).
- `locked` hides it unless `[clock.modes] locked = "normal"` (the lock has its own clock).
- `follow = "busy"` (not "covered" as the other widgets): it is centred and drifts, so any window on its workspace sends it to a free monitor.
- The window is the face plus the drift room (±10 % of the screen) and keeps that size; the input region is the face only.
- Without Hyprland (a plain qs load) its monitors stay empty and it never shows.

## Live test
1. `nix develop -c cargo test -p spectra-clock`.
2. `nix develop -c tools/drift-test/run.sh` and `nix develop -c tools/placement-test/run.sh`.
3. `nix develop -c tools/gallery/render.sh <out> all SceneBigClock` and look at the PNGs.
4. Live (by you): enable it on an empty monitor, open a window there (it slides to a free monitor), close it (back), lock (gone), watch it move a few px over some minutes.
Details: docs/running.md (big clock).

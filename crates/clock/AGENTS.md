# clock: notes for agents
Read the root AGENTS.md first; this file adds the rules for clock. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only (plus anyhow, serde, schemars); no other Spectra crate.
- The daemon only resolves where and when (monitors, follow targets, modes); the time, the drift and the move to another monitor are the shell's (`shell/modules/clock`, DesktopWidget and Placement).
- The face is the lock's left group (`LockClockGroup`, also drawn by LockSplitLayout): change the lock's look or place and both follow; never give the big clock its own sizes or position. `BigClockLock*` gallery pages fail on any offset.
- The drift path is pure JS (`shell/modules/clock/drift.js`), tested by `tools/drift-test`; keep it a few px a minute and no timer faster than the minute.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- Off by default (`[clock.widget] enable`).
- `locked` hides it unless `[clock.modes] locked = "normal"` (the lock has its own clock).
- `follow = "busy"` (not "covered" as the other widgets): any window on its workspace sends it to a free monitor.
- The window is the whole screen with exclusive zone -1 (never the usable area: a dock or the bar changing its zone must not move it); the input region is the face only.
- Drift is off by default (you, 2026-12-09: it must sit under the lock's clock).
- Without Hyprland (a plain qs load) its monitors stay empty and it never shows.

## Live test
1. `nix develop -c cargo test -p spectra-clock`.
2. `nix develop -c tools/drift-test/run.sh`, `nix develop -c tools/placement-test/run.sh` and `nix develop -c tools/bigclock-test/run.sh`.
3. `nix develop -c tools/gallery/render.sh <out> all SceneBigClock,BigClockLock,BigClockLockNoField,BigClockLockLaptop,BigClockLockLaptopNoField` and look at the PNGs.
4. Live (by you): enable it on an empty monitor, open a window there (it slides to a free monitor), close it (back), lock (the lock's clock lands exactly on it), open and close the dock (it stays put).
Details: docs/running.md (big clock).

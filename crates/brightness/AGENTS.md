# brightness: notes for agents
Read the root AGENTS.md first; this file adds the rules for brightness. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` and, for its node (197), `spectra-contracts` and `spectra-router` (plus anyhow, serde, serde_json, schemars, `rustix` for the sysfs watch, `zbus` for logind's SetBrightness); no other Spectra crate.
- Never call logind's SetBrightness on the real system bus in checks: a check daemon has `[brightness] enable = false`, or a private `DBUS_SYSTEM_BUS_ADDRESS` with `fake-radios` (crates/radios) and `SPECTRA_SYSFS` on a temp tree.
- Never run ddcutil or brightnessctl on real hardware, and never change real brightness, unless the user asks during a test. Live checks set `[brightness] enable = false`; tests use a fake `Runner`.
- Commands are argv lists, never a shell string.
- The event loop never awaits a command: detection in a spawned task, writes in per-monitor workers.
- Never ask the user to install ddcutil/brightnessctl: they ship in the package wrapper and the dev shell.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- The panel and keyboard writes go through logind (`Io::setter`); its first refusal switches that light to brightnessctl for good. Tests run on commands only (`run`, no sysfs, no logind) or pass an `Io` with a temp sysfs and a recording setter (`src/tests/lights.rs`).
- sysfs changes by other tools show (inotify on `brightness`, `actual_brightness`, `brightness_hw_changed`); the idle dim's own writes are ignored, and for 1.5 s after it lets go.
- A detection result from an older generation (monitors changed meanwhile) is dropped; a value set while a detection ran beats the detection's older read.
- Empty while a role in `ignore` can't be resolved yet, so an ignored monitor never shows up.
- One retry, 2.5 s after a detection that missed an external monitor; "no controllable monitor" is logged once per generation (key repeat).
- DDC values are scaled to the monitor's max (`Ddc { bus, max }`); `ddcutil detect` blocks with a bus but no connector are skipped (cannot map to a monitor).
- The doc comment on `system_runner` still says "tokio `Command`"; it runs on `spectra_core::rt::process` (smol).

## Live test
1. `nix develop -c cargo test -p spectra-brightness` (fake runner; real time and paused clock tests).
2. Live daemon checks: temp socket/config/state with `[brightness] enable = false`; `spectra brightness set 50` there must log nothing controllable, not touch a monitor.
3. `nix develop -c tools/gallery/render.sh <out> all Osd` for the brightness ring.
4. After touching this crate, its node or the OSD: `nix develop -c tools/router-test/load.sh`, then `nix develop -c tools/brightness-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra and fake-radios): the real shell on a nested Hyprland with fake lights only.
Details: docs/running.md (osd/brightness).

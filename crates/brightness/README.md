# spectra-brightness

The brightness module: controls monitor brightness, external monitors via ddcutil (DDC/CI) and laptop panels via brightnessctl. It publishes the values for the OSD and applies brightness changes from the CLI, the brightness keys and the OSD. On by default.

## How it works now
- On `WindowsChanged`/`RolesChanged` it detects the controllable monitors (Hyprland's monitors minus `ignore`) in a spawned task: `ddcutil detect --brief` maps DRM connectors to I2C buses, brightnessctl finds backlights. A detection that missed an external monitor retries once after 2.5 s (fresh monitors are often not DDC-ready).
- Publishes `BrightnessChanged` (a `BrightnessMap`, monitor → percent) as `state.brightness`; the OSD (crates/osd, `shell/modules/osd`) shows it.
- Changes come as `BrightnessSet { monitor, change }` from `spectra brightness up|down|set <0-100> [--monitor <spec>]` (no `--monitor`: all controllable monitors) and the `spectra:brightness_up|down` shortcuts (focused monitor).
- Idle dim (166): `Event::Dim(Some(p))` writes p % of the current value to the backlight (panel) monitors only, `Dim(None)` writes the value back; `state.brightness` is not touched (no OSD, and a key press while dimmed undims first).
- Writes: one worker per monitor that keeps only the latest pending value; a removed monitor's pending value is dropped and a running command killed. The event loop never awaits a command.
- Commands run through the `Runner` port (argv, never a shell); `system_runner()` is the real one, tests pass a fake. Timeouts: 5 s per read/write, 20 s for `ddcutil detect`.
- Config: `[brightness] enable` (true), `step_percent` (5, 1-50), `ignore` (monitor specs never controlled).
- ddcutil and brightnessctl ship in the spectra package (wrapper PATH) and the dev shell. External monitors need i2c-dev and `/dev/i2c-*` access: NixOS `hardware.i2c.enable` or `programs.spectra.brightness.enable` (with `programs.spectra.users`).
- History: decisions 041, 107 (docs/decisions/).

## Files
- `src/lib.rs`: `Config`, `Backend`, the runner, writers, the run loop.
- `src/detect.rs`: ddcutil and brightnessctl output parsers, one detection pass.
- `src/dim.rs`: the idle dim; `src/feature.rs`: `BrightnessFeature`; `src/tests.rs`.
- `crates/spectra/src/cli/brightness.rs`: the CLI; `nix/modules/nixos/brightness.nix`: `programs.spectra.brightness` (i2c access).

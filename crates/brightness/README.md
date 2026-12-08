# spectra-brightness

The brightness module: controls monitor brightness, external monitors via ddcutil (DDC/CI) and laptop panels through logind (brightnessctl as the fallback), and the keyboard backlight (166 KB). It publishes the values for the OSD and applies brightness changes from the CLI, the brightness keys and the OSD. On by default.

## How it works now
- On `WindowsChanged`/`RolesChanged` it detects the controllable monitors (Hyprland's monitors minus `ignore`) in a spawned task: `ddcutil detect --brief` maps DRM connectors to I2C buses, brightnessctl finds backlights. A detection that missed an external monitor retries once after 2.5 s (fresh monitors are often not DDC-ready).
- Publishes `BrightnessChanged` (a `BrightnessMap`, monitor → percent) as `state.brightness`; the OSD (crates/osd, `shell/modules/osd`) shows it.
- Changes come as `BrightnessSet { monitor, change }` from `spectra brightness up|down|set <0-100> [--monitor <spec>]` (no `--monitor`: all controllable monitors) and the `spectra:brightness_up|down` shortcuts (focused monitor).
- Idle dim (166): `Event::Dim(Some(p))` writes p % of the current value to the backlight (panel) monitors only, `Dim(None)` writes the value back; `state.brightness` is not touched (no OSD, and a key press while dimmed undims first).
- Laptop panel (166): found in sysfs (`/sys/class/backlight`, `SPECTRA_SYSFS` moves the root; a platform backlight before `acpi_video*`), else brightnessctl; written with logind's `Session.SetBrightness("backlight", dev, raw)` (no udev rule or root needed), brightnessctl after logind refuses once; watched with inotify, so another tool's change updates `state.brightness` (and the OSD).
- Keys (166): `{"type":"brightness_key","focused":"<monitor>","step":±1}` from the shell's `spectra:brightness_up|down`; `[brightness] keys` picks the screens: `"focused"` (default: the monitor under focus, as before; on a desktop with three DDC monitors that is the one you look at), `"all"`, `"panel"` (the laptop's, else the focused one). Without a focused monitor nothing changes.
- Keyboard backlight (166 KB): the first `/sys/class/leds/*kbd_backlight*` as `state.kbd_backlight` (`level`, `max`; max 0 without one), watched like the panel; `{"type":"kbd_brightness","step":±1}` or `"value":N` (a level) writes through logind (`"leds"`), else brightnessctl. The shell's `spectra:kbd_brightness_up|down` send it.
- Writes: one worker per monitor that keeps only the latest pending value; a removed monitor's pending value is dropped and a running command killed. The event loop never awaits a command.
- Commands run through the `Runner` port (argv, never a shell); `system_runner()` is the real one, tests pass a fake. Timeouts: 5 s per read/write, 20 s for `ddcutil detect`.
- Config: `[brightness] enable` (true), `step_percent` (5, 1-50), `ignore` (monitor specs never controlled), `keys` ("focused").
- ddcutil and brightnessctl ship in the spectra package (wrapper PATH) and the dev shell. External monitors need i2c-dev and `/dev/i2c-*` access: NixOS `hardware.i2c.enable` or `programs.spectra.brightness.enable` (with `programs.spectra.users`).
- History: decisions 041, 107 (docs/decisions/).

## Files
- `src/lib.rs`: `Config`, `Backend`, the runner, writers, the run loop.
- `src/detect.rs`: ddcutil and brightnessctl output parsers, one detection pass.
- `src/write.rs`: the per-light writers; `src/backlight/`: sysfs (`sysfs.rs`, the watch) and logind (`logind.rs`); `src/kbd.rs`: the keyboard and the sysfs watches; `src/keys.rs`: `[brightness] keys` and the shell's requests.
- `src/dim.rs`: the idle dim; `src/feature.rs`: `BrightnessFeature`; `src/tests.rs`.
- `crates/spectra/src/cli/brightness.rs`: the CLI; `nix/modules/nixos/brightness.nix`: `programs.spectra.brightness` (i2c access).

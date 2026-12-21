# spectra-idle

The idle module: turns the shell's idle reports into a dim, a lock request, screens off/on or a suspend, depending on the mode, the active exception modes and whether the laptop runs on its battery. Off by default.

## How it works now
- The shell measures idleness (`shell/modules/idle/Idle.qml`, Quickshell idle monitors, one per stage) and sends `{"type":"idle","stage":"dim"|"lock"|"screens_off"|"suspend","idle":bool}`; the daemon decides.
- The daemon publishes `state.idle` (the timeouts in force in seconds, respect_inhibitors, `on_battery`, `dimmed`, `dim_hint`) so the shell sets its monitors and draws the dim.
- Lock stage idle and allowed: `LockRequest` (handled by crates/lock). Screens-off stage: `Dpms(false)`, and `Dpms(true)` on activity (sent to Hyprland by crates/hyprland).
- `[idle] mode = "off"` (default) | `"timer"` (always) | `"context"` (the timer, but not while one of `except_modes` is on; default `["gaming", "sharing"]`).
- `lock_after_min` (10) and `screens_off_after_min` (15), 0-1440, 0 = never.
- On battery (166 ID1; `state.power` from crates/power: a present battery and on_battery): `[idle.battery]` `dim_after`, `lock_after`, `screens_off_after`, `suspend_after` in seconds (0-86400, 0 = never); an unset one takes the `[idle]` value, dim and suspend are never on AC. Switching source republishes the timeouts.
- Dim stage: `Event::Dim(Some(dim_percent))` (default 30: the panel's backlight at 30 % of its value, crates/brightness) and `state.idle.dimmed` (the shell's scrim on every monitor, and with `dim_hint = true` (default) the "Screens off in 30 s" pill); input or plugging in sends `Dim(None)`.
- Suspend stage: the rule action `launcher.power = "suspend"` (the launcher's suspend command), once per idle period, only on battery.
- `respect_inhibitors = true`: apps that ask to stay awake (video, call) hold the idle actions off (the shell's idle monitors honour inhibitors).
- `idle.hold` (from `except_modes`) holds every stage, dim and suspend too; `ModesChanged` re-evaluates, so an exception mode ending while idle fires the pending actions; no lock request while already locked, one per idle period.
- Screens are woken on the first `idle:false` after a daemon restart (their state is unknown then; DPMS on is idempotent).
- Woken without input (171): `WakeScreens` (a no-match on the lock's reader with the screens off) and an unlock (`LockChanged(false)`, e.g. a finger) turn on the screens this module turned off; without input they go off again after 30 s (`WAKE_HOLD`), input ends the hold.
- History: decisions 039, 166 (docs/decisions/).

## Files
- `src/config.rs`: `Config`, `Battery`, `IdleMode`, the timeouts in force; `src/lib.rs`: `allowed`, the stages, the run loop; `src/feature.rs`: `IdleFeature`; `src/tests.rs`, `src/battery_tests.rs`.
- `shell/modules/idle/Idle.qml`: the idle measuring (data only, no visuals); the dim's scrim and pill are in `shell/designs/minimal/`.

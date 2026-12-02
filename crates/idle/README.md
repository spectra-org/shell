# spectra-idle

The idle module: turns the shell's idle reports into a lock request or screens off/on, depending on the mode and the active exception modes. Off by default.

## How it works now
- The shell measures idleness (`shell/modules/idle/Idle.qml`, Quickshell idle monitors, one per stage) and sends `{"type":"idle","stage":"lock"|"screens_off","idle":bool}`; the daemon decides.
- The daemon publishes `IdleInfoChanged` (`state.idle`: enable, timeouts in seconds, respect_inhibitors) so the shell sets its monitors.
- Lock stage idle and allowed: `LockRequest` (handled by crates/lock). Screens-off stage: `Dpms(false)`, and `Dpms(true)` on activity (sent to Hyprland by crates/hyprland).
- `[idle] mode = "off"` (default) | `"timer"` (always) | `"context"` (the timer, but not while one of `except_modes` is on; default `["gaming", "sharing"]`).
- `lock_after_min` (10) and `screens_off_after_min` (15), 0-1440, 0 = never.
- `respect_inhibitors = true`: apps that ask to stay awake (video, call) hold the idle actions off (the shell's idle monitors honour inhibitors).
- `ModesChanged` re-evaluates, so an exception mode ending while idle fires the pending actions; no lock request while already locked, one per idle period.
- Screens are woken on the first `idle:false` after a daemon restart (their state is unknown then; DPMS on is idempotent).
- History: decision 039 (docs/decisions/).

## Files
- `src/lib.rs`: `Config`, `IdleMode`, `allowed`, the run loop; `src/feature.rs`: `IdleFeature`; `src/tests.rs`.
- `shell/modules/idle/Idle.qml`: the idle measuring (data only, no visuals).

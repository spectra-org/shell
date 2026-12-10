# spectra-lock

The lock module: the daemon side of the lockscreen. It validates `[lock]`, resolves the per-monitor views, turns lock requests into `LockWanted`, runs `on_lock`/`on_unlock` and holds sleep until the shell reports locked. The shell does the Wayland session lock and PAM. The user locks at session start and daily.

## How it works now
- Requests come from `spectra lock [--wait]`, the `spectra:lock` shortcut, idle (`LockRequest`), sleep (logind `PrepareForSleep`) and `at_start`; the daemon publishes `LockWanted(true)` and `LockInfoChanged` (`state.lock`, `state.lock_request`); the shell (`shell/modules/lock/Lock.qml`) locks with Quickshell's session lock and authenticates with PAM (`shell/assets/pam.d`, or `[lock] pam_dir`). The shell reports `locked` / `lock_failed`; the daemon then lets sleep go and runs `on_lock` (argv lists, in order, each capped at 10 s), and `on_unlock` after.
- Before sleep: a logind delay inhibitor (`logind.rs`; `before_sleep`, `sleep_wait_ms` default 2000, max 4500). No logind (or 5 s timeout): no lock before sleep, logged once.
- At start: `[lock] at_start = true` locks once per Hyprland instance at daemon start, never on a config reload; marker `$XDG_RUNTIME_DIR/spectra/locked-at-start-<instance>`.
- Defaults: entries `clock, date, password`; layout `split` (LK3: clock, date, field left; cards in a drawer on the right edge) (the only layout; `column` was removed, 126); `widgets = "cards"|"chips"`; `animation = true` with `animation_look = "blur"` (LM1) or `push` (LM3), `lock_from`, `unlock_to`.
- Entries: `clock`, `date`, `password`, `weather`, `calendar`, `media`, `notifications`, `battery`; unknown ones are left out with a warning. Without UPower on the system bus (probed once per load, 3 s) the daemon sends `upower: false` and the battery card has no device rows. The battery card also lists every listed connect device in reach with a charge (175, PL2: name and charge, at "glance" too; from `state.connect`, in the `[connect] devices` order, at most `[connect.menu] max_rows`); with no battery at all the card is left out.
- Privacy per entry: `[lock.privacy] media|weather|calendar|notifications|battery = "hidden"|"glance"|"full"` (default full, notifications glance; during sharing: glance at most).
- Per monitor: `[[lock.monitors]]` (`match`, entries, background, color, blur); `input` places the password field (`main` default).
- The PAM run at an autologin also unlocks the keyring, which waiting services pick up (111).
- The message under the field (wrong password, too many attempts, PAM errors) has a fixed two-line slot (a lockout text keeps its countdown): it fades in and out, wraps and elides after the second line, so nothing moves.
- History: decisions 038, 040, 046, 093, 094, 099 (docs/decisions/). 093 replaced 038's centred layout and redid 046's motion; 126 removed the centred `column` layout.

## Files
- `src/lib.rs`: the run loop (requests, sleep hold, commands, marker); `src/config.rs`: `[lock]`, overrides, unknown-entry drop.
- `src/resolve.rs`: per-monitor views; `src/logind.rs`: sleep adapter (zbus); `src/upower.rs`: UPower presence probe.
- `src/feature.rs`: `LockFeature` (at_start only on the first start, logind and UPower probes off the start path).
- `shell/modules/lock/`: data (Lock, LockShots, LockDebug).
- `shell/designs/minimal/Lock*.qml`: visuals (surface, layouts, cards, motion, preview).
- `tools/lock-motion-test/` (also `message.qml`: a message moves nothing); gallery pages Lock, LockCards, LockError, CalendarLock.

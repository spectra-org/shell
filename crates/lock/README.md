# spectra-lock

The lock module: the daemon side of the lockscreen. It validates `[lock]`, resolves the per-monitor views, turns lock requests into `LockWanted`, runs `on_lock`/`on_unlock` and holds sleep until the shell reports locked. The shell does the Wayland session lock and PAM. The user locks at session start and daily.

## How it works now
- Requests come from `spectra lock [--wait]`, the `spectra:lock` shortcut, idle (`LockRequest`), sleep (logind `PrepareForSleep`) and `at_start`; the daemon publishes `LockWanted(true)` and `LockInfoChanged` (`state.lock`, `state.lock_request`); the shell (`shell/modules/lock/Lock.qml`) locks with Quickshell's session lock and authenticates with PAM (`shell/assets/pam.d`, or `[lock] pam_dir`). The shell reports `locked` / `lock_failed`; the daemon then lets sleep go and runs `on_lock` (argv lists, in order, each capped at 10 s), and `on_unlock` after.
- Before sleep: a logind delay inhibitor (`logind.rs`; `before_sleep`, `sleep_wait_ms` default 2000, max 4500). No logind (or 5 s timeout): no lock before sleep, logged once.
- At start: `[lock] at_start = true` locks once per Hyprland instance at daemon start, never on a config reload; marker `$XDG_RUNTIME_DIR/spectra/locked-at-start-<instance>`.
- Defaults: entries `clock, date, password`; layout `split` (LK3: clock, date, field left; cards in a drawer on the right edge) (the only layout; `column` was removed, 126); `widgets = "cards"|"chips"`; `animation = true` with `animation_look = "blur"` (LM1) or `push` (LM3), `lock_from`, `unlock_to`.
- Entries: `clock`, `date`, `password`, `weather`, `calendar`, `media`, `notifications`, `battery`; unknown ones are left out with a warning. `battery` is dropped when UPower is not on the system bus (probed once per load, 3 s).
- Privacy per entry: `[lock.privacy] media|weather|calendar|notifications|battery = "hidden"|"glance"|"full"` (default full, notifications glance; during sharing: glance at most).
- Per monitor: `[[lock.monitors]]` (`match`, entries, background, color, blur); `input` places the password field (`main` default).
- The PAM run at an autologin also unlocks the keyring, which waiting services pick up (111).
- The message under the field (wrong password, too many attempts, PAM errors) has a fixed two-line slot (a lockout text keeps its countdown): it fades in and out, wraps and elides after the second line, so nothing moves.
- Fingerprint (171): `[lock] fingerprint = "auto"` (default) or `"off"`. The daemon asks fprintd on the system bus (`fingerprint/fprintd.rs`: `GetDefaultDevice`, `ListEnrolledFingers("")`, 3 s) at start and each time the shell reports locked, and follows logind's `LidClosed`; it publishes `state.lock_fingerprint` (`reader`: `off`/`available`/`unavailable`/`unknown`, `lid_closed`). With `available` or `unknown` the shell runs a second PAM conversation (`shell/modules/lock/LockFingerprint.qml`, PAM file `spectra-lock-fingerprint`: pam_fprintd only, `max-tries=3 timeout=30`) while the confirmed lock is shown, the lid open and the screens on; a match unlocks like the password. A timeout starts it again (after 10 in a row it rests until a key), an error before any prompt is retried twice then `unavailable`, fprintd's MaxTries is `locked-out`; both last until the next lock. Unlocking, the password's success, a closed lid or the screens off abort it at once (Quickshell kills the PAM process; fprintd releases the reader). The shell's status: `off`, `idle`, `waiting`, `no-match`, `locked-out`, `unavailable`; the field's placeholder says it plainly until mockup FL. A finger gives the keyring nothing: the shell asks `keyring_check` at each lock and after a finger unlock (`Lock.keyringLocked`, `Lock.keyringStillLocked`). Without a daemon the finger is off.
- History: decisions 038, 040, 046, 093, 094, 099, 171 (docs/decisions/). 093 replaced 038's centred layout and redid 046's motion; 126 removed the centred `column` layout.

## Files
- `src/lib.rs`: the run loop (requests, sleep hold, commands, marker); `src/config.rs`: `[lock]`, overrides, unknown-entry drop.
- `src/resolve.rs`: per-monitor views; `src/logind.rs`: sleep adapter and the lid (zbus); `src/upower.rs`: UPower presence probe.
- `src/fingerprint/`: `state.lock_fingerprint` (`mod.rs`) and the fprintd adapter (`fprintd.rs`: the probe, and the readers' `finger-present` and `VerifyStatus` signals); `src/keyring.rs`: is the login keyring locked (`keyring_check`).
- `src/feature.rs`: `LockFeature` (at_start only on the first start, logind and UPower probes off the start path).
- `shell/modules/lock/`: data (Lock, LockShots, LockDebug).
- `shell/designs/minimal/Lock*.qml`: visuals (surface, layouts, cards, motion, preview).
- `tools/lock-motion-test/` (also `message.qml`: a message moves nothing); `tools/lock-fingerprint-test/` (the finger's conversation against stand-in PAM stacks); gallery pages Lock, LockCards, LockError, LockFingerprint, CalendarLock.

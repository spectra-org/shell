# spectra-fingerprint

Fingerprints (171 FE1 + FH1; since 178 the Settings window's Fingerprints page): add and remove fingers over fprintd, like a phone. The daemon talks to fprintd on the system bus and publishes `state.fingerprint`; the shell draws the page and sends `fingerprint` messages (docs/protocol.md).

## How it works now
- `[fingerprint] enable = true` (default): Settings › Fingerprints (its rail row), the global `spectra:fingerprints` (toggles the window at that page) and `spectra fingerprint [enroll <finger> | list]`. No launcher row and no window of its own (178). The CLI sends `open`; the daemon bumps `state.fingerprint.open` and the shell opens Settings › Fingerprints (with a finger: straight into its scan).
- fprintd is asked only when the page asks (`refresh` when it shows, `close` when it goes): `GetDefaultDevice`, the reader's `name` and `scan-type`, `ListEnrolledFingers("")`. No fprintd: "fprintd isn't running"; no reader: "No fingerprint reader".
- Enroll (FE1): `Claim("")`, `num-enroll-stages` (the print's ridge count), the `EnrollStatus` signals, `EnrollStart(finger)`. Each `enroll-stage-passed` lights one more ridge from the centre out; retry statuses (`retry-scan`, `swipe-too-short`, `too-fast`, `finger-not-centered`, `remove-and-retry`) are hints that tint the lit ridges peach for 1.5 s; `enroll-completed` turns all green; `duplicate`, `data-full`, `disconnected`, `failed`/`unknown-error` end it. After every end: `EnrollStop`, `Release`.
- Fingers (FH1): one row per finger with the date Spectra added it (`<state>/fingerprints.json`, `{version, added: {finger: unix seconds}}`; fprintd keeps no date; a finger removed elsewhere loses its date). Delete with a confirm (`Claim`, `DeleteEnrolledFinger`, `Release`); the page has no "Remove all fingers" (the daemon still takes `delete_all`). "Add a finger" (the frame's main button): FingerprintPanel's picker of two hands (the added ones disabled), then the scan; Cancel stops it, Done goes back to the list.
- One claim at a time, held only while enrolling or deleting; released on stop, close, any error, a lock (`LockChanged(true)`; enroll and delete are refused while locked) and before the daemon stops (`FlushHold`/`Flush`). fprintd also drops a claim when the daemon's connection goes.
- Errors: `AlreadyInUse` → "The reader is busy" (the shell tries again every 3 s while the page or a panel shows); `PermissionDenied` (polkit: no agent, a dismissed prompt) → "Permission needed" with Back and Try again; enroll and delete may wait up to 120 s for a polkit prompt, other calls 10 s.
- History: decision 171 (docs/decisions/).

## Files
- `src/lib.rs` (`Config`), `src/feature.rs` (`FingerprintFeature`), `src/dates.rs` (the added dates).
- `src/session/mod.rs` (the messages, the state, claim and release), `session/reader.rs` (the fprintd adapter: calls with time limits), `session/status.rs` (one `EnrollStatus` → stage, hint, end).
- `src/tests/` (a fake fprintd on a private dbus-daemon; `fake.rs`).
- The D-Bus proxies, finger names and error names: `crates/fprintd` (shared with the lock).
- Shell: `shell/modules/fingerprint/` (`Fingerprint.qml` data, `names.js` names and hints), `shell/designs/minimal/fingerprint/` (the pieces: `FingerprintPrint`, `FingerprintScan`, `FingerprintList`, `FingerprintConfirm`, `FingerprintNotice`, `FingerprintLook`), `shell/designs/minimal/panels/FingerprintPanel.qml` (picker + scan, shared with the welcome), `shell/designs/minimal/settings/SettingsFingerprints.qml` (the page). Gallery pages FingerprintEnroll (every state) and Settings.
- CLI: `crates/spectra/src/cli/fingerprint.rs`.

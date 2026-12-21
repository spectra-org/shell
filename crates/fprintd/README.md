# spectra-fprintd

fprintd (`net.reactivated.Fprint`, system bus) for the daemon: the Manager and Device proxies (zbus), fprintd's ten finger names and what its D-Bus errors mean (`Failure`). No feature lives here; the lock (its reader probe and the readers' signals) and the fingerprint window (claim, enroll, delete) use it.

## How it works now
- `ManagerProxy::get_default_device`; `DeviceProxy`: `list_enrolled_fingers`, `claim`, `release`, `enroll_start`, `enroll_stop`, `delete_enrolled_finger`, `delete_enrolled_fingers2`, the `EnrollStatus` signal, the `name`, `num-enroll-stages` and `scan-type` properties.
- `failure(&zbus::Error)` / `failure_name(name)`: `NoService` (no fprintd), `NoReader`, `NoFingers`, `Busy` (AlreadyInUse), `Denied` (PermissionDenied, the bus's AccessDenied), `Other`.
- `FINGERS`, `is_finger`: `left-thumb` … `right-little-finger` (never `any`).
- History: decision 171 (docs/decisions/).

## Files
- `src/lib.rs` (the proxies, constants), `src/errors.rs`, `src/fingers.rs`; `src/fake.rs` (feature `fake`, tests only): a fake fprintd on a private bus (a reader that re-plugs at a new path, a restart, `EnrollStatus`/`VerifyStatus`) for the lock's and the fingerprint window's tests.

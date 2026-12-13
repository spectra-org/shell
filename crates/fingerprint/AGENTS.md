# fingerprint: notes for agents
Read the root AGENTS.md first; this file adds the rules for fingerprint. Tier: experimental.

## Rules
- A feature module: depends on `spectra-core` and `spectra-fprintd` among Spectra crates, plus zbus, anyhow, serde, serde_json, schemars.
- **Never call the real fprintd** (the system bus is shared, even in tools/sandbox): no `spectra fingerprint` against a daemon on the real system bus, never enroll or delete a real finger. Tests use the fake fprintd on a private dbus-daemon (`src/tests/fake.rs`, no service files); a live check runs the daemon with `DBUS_SYSTEM_BUS_ADDRESS` on a private bus. tools/sandbox sets `[fingerprint] enable = false`.
- fprintd is asked only on a `fingerprint` message, never at the daemon's start.
- Every path that claims must release: a new claim site goes through `Session::end_enroll` (EnrollStop when enrolling, then Release, then `FlushHold(false)`), and gets a test that the fake ends unclaimed.
- Only fprintd's ten finger names reach fprintd (`spectra_fprintd::is_finger`).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- fprintd keeps no date: Spectra's `fingerprints.json` does; fingers enrolled with another tool show "Added with another tool".
- `num-enroll-stages` is -1 until claimed; the print shows 12 ridges until it is known.
- `enroll-duplicate` does not say which finger matched: the page says "already added", not which.
- Enroll and delete need polkit's `enroll` action (auth_self_keep): without a polkit agent they fail with PermissionDenied. Spectra has no agent of its own yet (171, open).
- The state's `open` counter opens Settings › Fingerprints only when it changes within one connection (the first live state is the count so far).

## Live test
1. `nix develop -c cargo test -p spectra-fingerprint -p spectra-fprintd`.
2. `GALLERY_SCALE=2 GALLERY_CELLS=1 nix develop -c tools/gallery/render.sh <out> all FingerprintEnroll` and look at each state against docs/designs/mockups/Fingerprint.dc.html (FE1, FH1, the error screens) and Settings.dc.html (SE1, SE3).
3. A sandboxed daemon + qs on a headless sway with `DBUS_SYSTEM_BUS_ADDRESS` on a private bus and `[fingerprint] enable = true`: `spectra fingerprint` opens "Spectra Settings" at Fingerprints, the state says `no-fprintd`, `spectra fingerprint list` fails with "fprintd is not running".
4. On a reader (only the user, on their machine): open, add a finger (polkit asks), see the ridges fill and a hint, remove it, lock while enrolling (released), `spectra fingerprint list`.
Details: docs/running.md (fingerprints).

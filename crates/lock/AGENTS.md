# lock: notes for agents
Read the root AGENTS.md first; this file adds the rules for lock. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` and `spectra-fprintd` (the fprintd proxies, shared with the fingerprint window) among Spectra crates, plus `zbus` (logind, UPower), anyhow, serde, schemars.
- Never lock the session and never send `lock` to a daemon a real shell uses (the user's default socket). Checks use a temp `SPECTRA_SOCKET`, `SPECTRA_CONFIG`, `XDG_STATE_HOME`.
- Never talk to the real fprintd or run pam_fprintd in a check: the system bus is shared even in tools/sandbox (its config sets `[lock] fingerprint = "off"`). The finger's logic is checked against stand-in PAM stacks (`tools/lock-fingerprint-test`), the daemon side with fakes (`fingerprint/tests.rs`). `SPECTRA_LOCK_PREVIEW=pam` runs the finger too when the daemon says a reader is there.
- Shell load checks set `SPECTRA_LOCK_PREVIEW=1` (overlay windows, no PAM, any Enter/Esc closes); `=pam` runs real PAM in the preview (Esc closes). Never the real session lock in checks.
- `at_start` may lock only on the daemon's first start, never on a config reload. The shell's own start lock (192) only on the first load of a qs process, never on a QML reload (`startChecked` is persisted).
- A hung system bus must never stall the lock or the daemon's start: logind, UPower and fprintd are probed with timeouts in spawned tasks.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- The finger needs `/run/current-system/sw/lib/security/pam_fprintd.so` (NixOS links it with `services.fprintd.enable`); elsewhere `[lock] pam_dir` with an own `spectra-lock-fingerprint`. pam_fprintd gives no "finger on the reader" event: there is no scanning state.
- A finger never unlocks the login keyring (pam_gnome_keyring needs the password).
- Without `XDG_RUNTIME_DIR` or `HYPRLAND_INSTANCE_SIGNATURE`, `at_start` has no marker and locks at every daemon start (logged).
- A failed marker write is logged only; it never affects locking.
- `spectra lock --wait` retries up to 60 s while the daemon is down, then errors and sends nothing; the daemon keeps a request until the shell locks.
- UPower probe: absent sets `upower: false` (the battery card then shows only the phone and never touches UPower); a failing or hung bus counts as present (Quickshell would log "Could not start UPower" otherwise, 099).
- Desktop snapshots are experimental (`SPECTRA_LOCK_SNAPSHOT=1`); the lock starts transparent over the live desktop.
- A finger match within 1.5 s of the first prompt after a lock or wake is dropped (193, power-button readers); probes that permit at once set `freshAfter: 0`.
- `locked` waits for every lock view's lock-in (`LockSettle`, 3 s cap): a sleep holds until then; `on_lock` runs ~0.6 s after the lock-in starts.
- Timing log: `[lock] debug = true` or `SPECTRA_LOCK_DEBUG=1` writes `<state>/lock-debug.log` (the one before: `.1`).
- Startup line for Hyprland: `spectra lock --wait || hyprctl dispatch 'hl.dsp.global("spectra:lock")'` (the shortcut locks in the shell without the daemon).

## Live test
1. `nix develop -c cargo test -p spectra-lock`.
2. Shell with `SPECTRA_LOCK_PREVIEW=1` on a temp socket/config/state; trigger the preview, check layout and cards, Esc closes.
3. `nix develop -c tools/gallery/render.sh <out> all Lock,LockCards,LockDevices,LockPower,LockError,LockFingerprint` (`GALLERY_CELLS=1`: one picture per finger state); motion and message probe `nix develop -c tools/lock-motion-test/run.sh`; the finger's conversation `nix develop -c tools/lock-fingerprint-test/run.sh`.
4. The start lock in a nested Hyprland: `nix develop -c nix shell nixpkgs#labwc nixpkgs#wlr-randr nixpkgs#wlrctl -c tools/lock-motion-test/boot.sh /tmp/claude-$UID/lockboot` (the session lock before any layer maps, shown whole; frames in the out dir).
5. Sleep, lid and hibernate on real hardware (only the user): close the lid unlocked, open it: the whole lock at once; the finger ready within about a second.
6. Fingerprint on real hardware: only the user, on their machine (a reader, `services.fprintd.enable`, an enrolled finger): lock, touch, a wrong finger three times (locked-out), wait 30 s (restarts), close the lid.
Details: docs/running.md (lock).

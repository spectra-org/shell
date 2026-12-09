# lock: notes for agents
Read the root AGENTS.md first; this file adds the rules for lock. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only among Spectra crates, plus `zbus` (logind, UPower), anyhow, serde, schemars.
- Never lock the session and never send `lock` to a daemon a real shell uses (the user's default socket). Checks use a temp `SPECTRA_SOCKET`, `SPECTRA_CONFIG`, `XDG_STATE_HOME`.
- Shell load checks set `SPECTRA_LOCK_PREVIEW=1` (overlay windows, no PAM, any Enter/Esc closes); `=pam` runs real PAM in the preview (Esc closes). Never the real session lock in checks.
- `at_start` may lock only on the daemon's first start, never on a config reload.
- A hung system bus must never stall the lock or the daemon's start: logind and UPower are probed with timeouts in spawned tasks.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- Without `XDG_RUNTIME_DIR` or `HYPRLAND_INSTANCE_SIGNATURE`, `at_start` has no marker and locks at every daemon start (logged).
- A failed marker write is logged only; it never affects locking.
- `spectra lock --wait` retries up to 60 s while the daemon is down, then errors and sends nothing; the daemon keeps a request until the shell locks.
- UPower probe: absent sets `upower: false` (the battery card then shows only the phone and never touches UPower); a failing or hung bus counts as present (Quickshell would log "Could not start UPower" otherwise, 099).
- Desktop snapshots are experimental (`SPECTRA_LOCK_SNAPSHOT=1`); the lock starts transparent over the live desktop.
- Timing log: `[lock] debug = true` or `SPECTRA_LOCK_DEBUG=1` writes `<state>/lock-debug.log` (the one before: `.1`).
- Startup line for Hyprland: `spectra lock --wait || hyprctl dispatch 'hl.dsp.global("spectra:lock")'` (the shortcut locks in the shell without the daemon).

## Live test
1. `nix develop -c cargo test -p spectra-lock`.
2. Shell with `SPECTRA_LOCK_PREVIEW=1` on a temp socket/config/state; trigger the preview, check layout and cards, Esc closes.
3. `nix develop -c tools/gallery/render.sh <out> all Lock,LockCards,LockError`; motion and message probe `nix develop -c tools/lock-motion-test/run.sh`.
Details: docs/running.md (lock).

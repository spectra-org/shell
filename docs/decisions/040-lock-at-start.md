# 040 Lock at session start
Status: done · Source: you + inferred

**Decision:** Starting the session locked is a config option, not a script: `[lock] at_start = true` (default `false`). You want it on (you log in automatically, and the lock password unlocks your keyring, 038).

**How (inferred):**
- **The daemon owns it.** At start, with `at_start` on, it sets the lock request (`state.lock_request`), the same held request as `spectra lock` (038). The shell locks the moment it connects and sees it. No polling for a layer, no `sleep 0.4`, no `hyprctl dispatch`.
- **Only once per session.** The daemon writes a marker `$XDG_RUNTIME_DIR/spectra/locked-at-start-<HYPRLAND_INSTANCE_SIGNATURE>`. A daemon restart (crash, config change) finds it and doesn't lock again. Logging out and in is a new Hyprland instance, so it locks again.
- **Start-up:** with the home-manager module (031), both units start with the graphical session, so nothing in your Hyprland config is needed: `programs.spectra.settings.lock.at_start = true`. Until you enable the module, your autostart runs `spectra daemon` and `qs -p …`, and `caelestia-lock-on-start` goes away.
- **Keyring:** unchanged from 038. The lock's PAM stack ends in `pam_gnome_keyring`, so the first unlock after login unlocks the login keyring. Your `await-keyring-unlock` lines keep Signal, Nextcloud and Bitwarden waiting until then. Unlocking later (after `spectra lock`) doesn't touch the keyring, which is already open.

**Flaws:**
- **Fails open if the daemon doesn't start.** No daemon, no request, no lock. The shell alone can't know you want it (the config lives in the daemon). Logged at least by systemd.
- **A moment of desktop before the lock.** From Hyprland's first frame until the shell is up and locked, the desktop shows. Autostart apps that wait for the keyring show nothing; others could. Caelestia has the same gap (longer: it waits for its wallpaper layer, then 0.4 s).
- **The marker is per Hyprland instance.** If `HYPRLAND_INSTANCE_SIGNATURE` is unset (not under Hyprland), it falls back to locking at every daemon start.

**Open:** none.

**Later (visual, future scope):** a lock and unlock animation like Caelestia's. Now 046.

**Rulings (build):** the marker path is resolved in `main.rs` from the environment and passed in a `#[serde(skip)]` field of the lock `Config`, so the crate never reads env. If `XDG_RUNTIME_DIR` is unset, it locks at every start like the unset-instance case (logged once). The marker is written only when the shell first reports locked (`LockChanged(true)`), not at request time: a daemon restart before the lock is confirmed requests it again (fail closed). It is created create-new; a write error is logged (`lock: at_start marker ...`) and never affects locking.

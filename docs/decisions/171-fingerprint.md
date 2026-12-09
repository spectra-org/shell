# 171 Fingerprint (fprintd): the lock, the vault, enrolling
Status: accepted (you asked for all three); looks picked (FL1 + KR1, FE1 + FH1, FV2) · Source: you (2026-12-09: "fprintd could have some more support on spectra. most importantly the lock screen must work with it, 2. would be cool if spectra-vault could have an integration with that too, so one could allow the vault to unlock via fingerprint instead of master password or pin, and 3rd would be nice if the fprintd enrollment would have a ui that is nice to look at and help with the process, like phones have") + inferred (the shape below)

**Picked (you, 2026-12-09: "FL1 KR1, FE1 FH1, FV2"):** **FL1** (a fingerprint glyph in the password field, "Password or finger", states in the message line), **KR1** (after a finger unlock with the keyring still locked, the lock stays one step and asks for the keyring password; Esc or 10 s skips), **FE1** (the drawn fingerprint whose ridges light per stage from the centre out), **FH1** (the list of fingers, delete with a confirm, "Add a finger" menu), **FV2** (the vault finger first like Touch ID, "Use PIN" and "Use master password" as links).

**Today:** the lock authenticates through its own PAM file (`shell/assets/pam.d/spectra-lock`: faillock + pam_unix + the keyring), started only on submit; fprintd is never asked, even with `services.fprintd.enable` (your thinkpad and workstation).

**Decision:**
1. **Lock:** a second PAM conversation (`spectra-lock-fingerprint`, pam_fprintd only) runs beside the password one while the lock is shown, when fprintd has a reader with an enrolled finger; a match unlocks like the password. Retries after a no-match (fprintd's own limit), restarts after a timeout or a wake; not while the lid is closed. The keyring still needs the password (pam_gnome_keyring gets no secret from a finger): the lock says so after a fingerprint unlock only when the keyring is still locked. A fingerprint indicator on the lock (mockup FL). `[lock] fingerprint = "auto"|"off"` (auto: on when a finger is enrolled).
2. **Vault:** fingerprint as user verification and as a quick unlock instead of the PIN, after one unlock with the master password per session (or boot); the master password stays the only way after a restart. How the key is held is picked from the options in the research (mockup FV for the sheet).
3. **Enrolling:** a Spectra window to enroll and remove fingers over fprintd's D-Bus (Device.EnrollStart, EnrollStatus), with a finger picture filling per stage and hints from fprintd's retry statuses (centre, too short, remove and retry), like phones (mockup FE). Opened from the launcher ("Fingerprints") and `spectra fingerprint enroll`; a runtime action (config can't scan a finger).

**Why:** fprintd is enabled on two of your machines and Spectra ignores it.

**Flaws:**
- A finger can't unlock the login keyring or derive the vault's key; both need a key held somewhere while locked (a weaker guarantee than the master password).
- pam_fprintd blocks its conversation until a scan or a timeout; two conversations at once must not leak a half-done one past an unlock.
- No reader here to test on: tests against a fake fprintd on a private bus; live bugs later.
- Enrolling may need polkit (`net.reactivated.fprint.device.enroll`), which needs a polkit agent; Spectra has none yet.

**Mockups:** docs/designs/mockups/Fingerprint.dc.html

**Open:** your picks on the boards; the vault's key-holding option; whether the lock tries the finger before the first keypress or only on a touch.

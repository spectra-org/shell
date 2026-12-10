# 172 Polkit agent: Spectra's own authentication dialog
Status: accepted (you: PA1; FO1 inferred) · Source: you (2026-12-10: "3 great lovely", then "PA1 is fine do that") + inferred (from 171's open point: enrolling a finger needs polkit, and polkit-gnome's GTK dialog is what asks today)

**Picked (you, 2026-12-10: "PA1 is fine do that"):** **PA1** (the centred sheet over a scrim on the focused monitor, VK1's shape). Inferred: **FO1** (finger first, the NixOS default; no PAM change), no Quickshell details patch for now (the dialog shows polkit's message and the action id; the patch stays Open).

**Decision:** the shell's qs registers as the session's polkit agent (`Quickshell.Services.Polkit`) and shows each request on an Overlay layer-shell surface with exclusive keyboard, in the minimal design; polkit-gnome goes. Look picked from PA1 (a centred sheet over a scrim, the vault's VK1), PA2 (a card out of the bar) or PA3 (the lock's look on every monitor); finger and password order from FO1 (finger first, NixOS's stack), FO2 (password first, Enter alone hands over to the finger) or FO3 (password only). Mockup `docs/designs/mockups/Polkit.dc.html`. **Recommended: PA1 + FO1.**

**Today:** your dotfiles run `polkit-gnome-authentication-agent-1` as a hand-written systemd user unit (`modules/desktop/hyprland/polkit.nix`, wanted by graphical-session.target). It asks for fprintd's `enroll` (auth_self_keep), pkexec (e.g. the recorder without 044's wrapper), `systemctl` on system units, udisks mounts.

**Research (2026-12-10):**
- **Quickshell 0.3.2** (nixpkgs; source checked): `PolkitAgent { path; isRegistered; isActive; flow; signal authenticationRequestStarted }` and `AuthFlow { message, iconName, actionId, cookie, identities, selectedIdentity (settable: restarts PAM for that user), isResponseRequired, inputPrompt, responseVisible, supplementaryMessage, supplementaryIsError, isCompleted, isSuccessful, isCancelled, failed; submit(text), cancelAuthenticationRequest(); signals authenticationSucceeded, authenticationFailed (a fresh PAM session starts by itself), authenticationRequestCancelled }`; `Identity { id, string (name), displayName, isGroup }`. Requests are queued, one flow at a time. It registers for the logind session of the qs process (`polkit_unix_session_new_for_process(getpid())`, object path `/org/quickshell/Polkit` by default) and takes the listener over across a QML reload. It logs only "submitting response" (debug), never the value.
- **Details are dropped:** Quickshell's `initiate_authentication` ignores `PolkitDetails` (`/*unused*/`), so `polkit.subject-pid`, `polkit.caller-pid`, pkexec's `program`/`command_line`/`user` and systemd's `unit`/`verb` don't reach QML. Without them the dialog shows polkit's message (pkexec's names the program) and the action id only. Showing who asked needs a small Quickshell patch (an `AuthFlow.details` map), upstream or carried in the flake.
- **One agent per session:** polkitd refuses a second one for the same subject ("An authentication agent already exists for the given subject"); `isRegistered` stays false. So polkit-gnome must be off. There is no NixOS option for it (GNOME and KDE start their own); home-manager has `services.polkit-gnome.enable` and `services.hyprpolkitagent.enable`; yours is a custom unit, removed by hand. A qs in a systemd user unit has no logind session of its own; polkit falls back to the user's display session (your polkit-gnome unit proves it works the same way).
- **The helper:** polkit 127 (installed) runs `polkit-agent-helper-1` socket-activated as a hardened system service (`polkit-agent-helper@.service`), not setuid; it runs the `polkit-1` PAM service as the chosen identity. The agent only relays PAM's prompts and the answers; only the helper's PAM success authorizes (the agent can't verify a finger itself, as the vault does).
- **PAM prompts:** `pam_unix` asks "Password: " (echo off); NixOS adds `pam_fprintd` as `sufficient` before it in polkit-1 whenever `services.fprintd.enable` (`security.pam.services.polkit-1.fprintAuth` defaults to it; your thinkpad and workstation). pam_fprintd sends text only ("Place your finger on the fingerprint reader", errors on no match) and blocks until a match, 3 failures or its timeout (30 s); the password prompt comes after. One conversation: finger and password can't run side by side as on the lock (171). Enrolling is the exception (inferred): the enroll window holds the reader's claim, so pam_fprintd fails at once and that prompt is password only. `auth_admin` actions list the members of `wheel` (NixOS's admin identities) as identities; `auth_self*` only you.
- **Caelestia** has no polkit UI (nothing in its store path); nothing to port.

**Rules (every variant):**
1. Overlay layer, exclusive keyboard, on the focused monitor (PA3: dims all); a click outside never cancels; Esc and Cancel do.
2. Always shown: polkit's message, the action id, the identity; with the patch, who asked (name and PID from `/proc/PID/comm` and `exe` only, never another process's `environ` or `cmdline`) and pkexec's program and command line, under Details.
3. The password goes to `flow.submit()` and the field is cleared in the same handler; never logged, never in a binding, never sent to the daemon. The daemon hears only "a request is open" (the bar's shield, modes).
4. The dialog asks only what PAM asks; never for the vault's master password or anything else.
5. While locked no dialog (the request waits); while sharing, the message and details are hidden from the share (130).
6. `[polkit] enable = true`, `details = "collapsed"|"open"`; the home-manager module asserts `services.polkit-gnome.enable` and `services.hyprpolkitagent.enable` off when enabled; FO2/FO3 need a NixOS option (`programs.spectra.polkit.fingerprint`) that edits the polkit-1 stack.

**Why:** a dialog in the desktop's own look, that apps can't cover, which also closes 171's open point (enrolling needs an agent); one fewer GTK process.

**Flaws:**
- Wayland has no trusted path: any client with layer-shell can draw the same dialog. The exclusive overlay stops covering and key snooping, not imitation.
- Without the Quickshell patch "who asked" is missing (only polkit's message and the action id); the patch is ours to carry until upstream takes it.
- The agent lives in the shell's qs: if the shell is down or reloading badly, nothing answers polkit (pkexec fails, enrolling fails); polkit-gnome as a fallback can't run beside it.
- FO1 makes you wait for the finger (up to 30 s or 3 tries) before the password opens; FO2 changes the system PAM stack.
- No reader here (desktop): the finger path is tested only on the thinkpad, live.

**Open:**
- Pick PA1–PA3 and FO1–FO3.
- The Quickshell details patch: upstream first, or carry it in the flake.
- Whether polkit requests while locked should show on the lock instead of waiting.
- Whether the daemon should restart the agent's registration (or warn) when another agent holds the session.

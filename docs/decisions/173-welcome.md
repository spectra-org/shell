# 173 Welcome: the first login after an install
Status: accepted (WL1; KB2, VS1, VA1, AS1 with AS2, CK1: you, 2026-12-10: "i like your decisions (recommended ones)") · Source: you (2026-12-10: "can we please work on the onboarding of this desktop on a newly installed system"; asked what that means, you picked OB1: a welcome window on the first login that walks through what config can't hold; not an install template or `spectra doctor`; then "for onboarding it could make sense to make vault be the first one to log in to so the rest can be logged in with its capabilities?") + inferred (everything below unless marked)

**Decision (inferred):** a Welcome window on the first login after an install. It walks through only what config can't hold (sign-ins, a finger, the room, binds the user's Hyprland config lacks) and writes only app state, never config.toml: for config it shows the Nix or Lua lines to copy. Mockup `docs/designs/mockups/Welcome.dc.html`.
- **When:** once, on the first login where no `$XDG_STATE_HOME/spectra/welcome.json` exists (written on Done or Skip all, with the steps finished); never while locked, in game or sharing mode (it waits for the next normal moment), never blocks the desktop, every step skippable. Reopened by the launcher row "Welcome" and `spectra welcome`; `[welcome] enable = true` (false: never by itself, the row and CLI still work).
- **Steps, each shown only when it applies:**
  1. **Hello:** what Spectra is, the active design, style and theme (read-only; where to change them in Nix).
  2. **Vault first** (you; when spectra-vault is installed): sign in with the Passwords app's own add-account flow (VS). The secret never enters the welcome or the daemon; the step shows only signed in / locked.
  3. **Nextcloud:** one sign-in other apps can use (174, drafted separately; this step only links to its flow).
  4. **Music, Calendar, Home:** each opens the app's existing Add account flow (106); each optional; an account already declared in config shows "managed by config" instead.
  5. **This computer's room** (121, HA1): when home has an account and no room is set.
  6. **Fingerprint** (171): when fprintd has a reader; opens the Fingerprints window (`spectra:fingerprints`), or embeds its FE1 enroll page.
  7. **Keys:** Spectra's globals and whether Hyprland binds them; the `hl.bind` Lua lines to copy for the unbound ones (KB).
  8. **Checks** (read-only): what will silently break: another notification server, another polkit agent while `[polkit] enable`, no Secret Service / a locked or missing default keyring, the portals (Hyprland's, Files' FileChooser), Spectra not under graphical-session.target (CK).
  9. **Done:** what was set, what was skipped (reopen any step later).
- **Look: WL1 (you, 2026-12-10: "WL1 i like best")**, a full-screen stepper on the focused monitor: one big card over a blurred scrim, progress dots, Back / Skip / Continue; Esc closes it, the launcher row brings it back. Not picked: WL2 a centred window with the step list on the left, WL3 a checklist card docked in a corner that stays until done (non-blocking, smallest). Keys: KB1 a cheat-sheet grid, KB2 a list with "Copy line" per row (recommended). Checks: one list, CK1.
- **Fill from your vault (you asked; VA options):** after the vault step, a sign-in form of another app offers "Fill from your vault". The vault finds the item by the server URL and you confirm in the vault's own sheet.
  - **VA1 (recommended):** the vault fills the app's field as it autofills (its Fill sheet types with wtype, or the AT-SPI bubble); the app sends the vault only its window class and the server URL, never gets a secret over the socket; nothing passes through Spectra's daemon or shell. VS1 a "Fill from vault" button in the form that opens the vault's sheet (works with `[autofill] enable = false`, the default); VS2 the vault's existing bubble at the field (no app change, needs autofill on).
  - **VA2:** the app asks the vault over its socket for the item, and after your confirmation stores its own copy in the keyring. Breaks the vault rule (secrets only in the vault's two qs processes) through a new channel.
  - **VA3:** the app keeps only a reference to the vault item and asks for the secret at each connect. No copy, but every app waits until the vault is unlocked (music at login, calendar sync), and the vault rule breaks as in VA2.
  - **Browser sign-ins need nothing new:** Nextcloud's Login Flow v2 (174, the calendar) and Home Assistant's sign-in run in the browser, where the vault's extension already fills them, and the app gets its own revocable token, never the password.

- **Autostart after the sign-ins (you, 2026-12-10: "for autostart in my dotfiles, signal, vesktop, etc annoy on first boot as they arent logged in yet and need vault for me to log them in or similar things"):** your dotfiles start Signal and Vesktop from Hyprland's start hook (`my.desktop.autostart`, with `afterKeyringUnlock` / `afterTray` gates rendered as `hl.on("hyprland.start", …)`).
  - **AS1 (recommended):** a systemd user target `spectra-signed-in.target`, started by the vault service itself when an account unlocks (the daemon still learns nothing of the vault, as `crates/vault-client` holds today), and by the daemon at login once the welcome was finished before (so later logins never wait for the vault). Autostart units are `WantedBy` it instead of `graphical-session.target`. Spectra ships the target (home-manager module); the vault gets one `systemctl --user start` on its first unlock per session.
  - **AS2:** `spectra after-unlock -- <cmd>` for exec lines: waits until AS1's target is active, then execs. Sugar over AS1 for Hyprland-started apps like yours (`afterVault = true` beside your `afterKeyringUnlock`).
  - **AS3:** the welcome lists the autostarted apps and starts each after you've signed in. Needs the list at runtime (the .desktop autostart dir or a config list); click-driven; nothing for later logins.

**Why:** a fresh install starts with empty app state: no accounts, no finger, no room, and binds the user may not have; config covers the rest. Shown once, in one place, instead of discovering each app's Accounts page.

**Flaws:**
- VA1 still leaves a copy: the app needs the password to sign in and stores it in the keyring (106), as if typed; the vault rule holds (the channel is your keyboard), but a password changed in the vault isn't followed. Only browser sign-ins (tokens) avoid that.
- VS1 adds a small vault protocol message (`fill_request {class, url}`) and a button to each app's form; VS2 needs autofill (AT-SPI on, off by default) and a Qt a11y tree from the apps' qs windows, unverified.
- Reading binds: `crates/hyprland`'s `ipc::request` sends any command on `.socket.sock`, so `j/binds` (hyprctl's `binds -j`) is one call there; a global shows as dispatcher `global`, arg `spectra:<name>` in the classic config. Unverified with 0.57's Lua `hl.dsp.global` (check on a nested Hyprland first). A bind via a submap, a script (`hyprctl dispatch` in an exec) or another key name is missed; the step says "looks unbound", never "broken".
- The list of globals lives in QML (`GlobalShortcut` names across modules) and in docs/running.md; the step needs one list the daemon knows (a generated table), or it drifts.
- Checks need care not to start things: name-owner queries only (`NameHasOwner`, never a call that D-Bus-activates the portals or a secrets service); fprintd's reader check activates fprintd once.
- A first-login window competes with 040's lock at start: it shows after the first unlock.
- AS1/AS2: an app that never needs the vault but is put behind the target waits for nothing useful; only gate the ones you sign into. Skip the vault step (or don't use the vault) on the first login and the target is never reached that session: the welcome's Skip and Done must start it too, and a timeout (inferred: 10 min, then a notification) keeps a forgotten welcome from holding apps forever. Your autostart runs from Hyprland, not systemd units, so AS1 alone means moving Signal and Vesktop to user services (AS2 avoids that).
- Steps live in other repos' UIs (vault, music, calendar, home): the welcome only opens them and watches their state, so the look jumps between windows, with WL1 the most: an app's sign-in window opens over the stepper, which drops its scrim while that window is open (inferred).

**Open:**
- Picked: WL1, KB2, VS1, VA1, AS1 with AS2 for exec lines, CK1 (you, 2026-12-10: "i like your decisions (recommended ones)"). The target is `spectra-signed-in.target` (inferred, as proposed).
- The target's name (`spectra-signed-in.target` vs `spectra-vault-unlocked.target`: the second lies once "welcome done" also starts it).
- Whether the keys step offers a Nix option instead (`programs.spectra.hyprland.binds`, written like 140's superTap binds) so the lines needn't be copied by hand.
- Whether "Done" also writes a short summary to the notification history.
- The fingerprint step: open the window or embed FE1.
- Later: the phone (170; you, 2026-12-10: "far from ready"), not in the welcome until the app is.

# 170 Phone: a Spectra app over KDE Connect
**Renamed to "connect"** (you, 2026-12-10: "its not really fitting name, maybe change it to something more along the lines of kdeconnect"; see 175): the repo `connect`, `spectra-connect`, `crates/connect-client`, `state.connect`, the rules `connect.*`, `[connect]` and `connect.toml`, the bar entry `connect`, `programs.spectra.connect`. Below are the names it was built with.
Status: accepted (you: "go build it"); looks picked (PB1, PP1, PL2, PS1, PF1+PF3 with the phone in Files' places, PN3) · Source: you (2026-12-09: "kdeconnect is very cool but i dont like the interface that i have installed to make use of it, also many features arent supported over it bc of hyprland or whatever, maybe we could have another spectra app that makes this work nicely?", then "clipboard works actually really good over it already. but yes i like your ideas, go build it") + inferred (the split, the shape)

**Picked (you, 2026-12-09: "PB1 PP1 PL2 PS1, PF yes proper support into spectra files, maybe shows up in places?, PN3"):** **PB1** (phone glyph, a dot for a pairing request or unread messages), **PP1** (header, five round actions, command rows), **PL2** (a phone row in the lock's battery card; messages counted in the notifications card), **PS1** (two-pane messages window), **PF1 + PF3** (Files' menu and `gp`, launcher rows) and, inferred from "shows up in places", the phone in Files' Places: its storage browsed through kdeconnectd's SFTP plugin (mounted on demand); **PN3** (a Reply button that turns into a field: the notification server gains `inline-reply`, `NotificationReplied` and the placeholder hint).

**Decision:** a new app repo `phone` (like music or files): a client of the running `kdeconnectd` over its D-Bus interface (`org.kde.kdeconnect`), not a new implementation of the KDE Connect protocol. The phone side stays the official KDE Connect app; pairing, TLS and the plugins stay in kdeconnectd (`services.kdeconnect`, already in your dotfiles).
- `phone-core` (Rust): devices (name, type, reachable, paired), battery and charge, network, ping, find my phone, share files and URLs, run commands, SMS conversations (list, read, send), pairing requests; a socket service `spectra-phone` with a versioned `hello`; tested against a fake kdeconnectd on a private bus.
- The shell: `crates/phone-client` and a `phone` daemon feature (state: devices, battery, reachable; rule triggers and conditions `phone.connected`, `phone.battery`), a `phone` bar entry with a popout, a phone card on the lock screen (privacy levels hold), "Send to phone" in Files and the launcher.
- An SMS window in the app's QML (the kit's look), replacing `kdeconnect-sms`.
- Phone notifications: kdeconnectd already posts them to the notification server; checked first whether Spectra shows them with reply and dismiss; only what is missing is built.

**Not built:** a clipboard bridge (you: it already works well); remote input (phone as touchpad/keyboard, presentation pointer: kdeconnectd needs KWin's fake input or the RemoteDesktop portal, which Hyprland's portal lacks; parked in gaps "Later" until one approach is verified); screen mirroring (krfb).

**Why:** the indicator and the separate KDE windows don't fit the desktop; the daemon itself works.

**Flaws:**
- Depends on kdeconnectd (Qt, KF6) and its D-Bus interface, which is not a stable public API (pin and test against the nixpkgs version, 26.08).
- SMS sync through kdeconnect is flaky on the daemon's side; a nicer window doesn't fix that.
- One more repo: releases, kit pins, a `*-core` dependency of the shell.
- No phone to test against in checks: everything against the fake kdeconnectd; live bugs come later.

**Mockups:** docs/designs/mockups/Phone.dc.html

**Open:** your picks on the mockup boards; whether the SMS window opens from the launcher too; Valent as a second provider (different D-Bus interface) later.

**As built in the shell (branch `phone`, inferred details):** `crates/phone-client` (a `host` client: `state.phone` without SMS or command lines, `PhoneChanged` for the rules, the shell's `phone` messages; `last_seen_ms` noted by the daemon), rule triggers and conditions `phone.connected` (true|false) and `phone.battery` ({ below, above }); `[phone]` and phone.toml in the config schema. PB1 (`phone` bar entry, not in the defaults; a yellow dot for a pairing request, a primary one for unread messages), PP1 (`designs/minimal/phone/`), PL2 (the battery card lists the phone in reach, also at "glance"), PF3 (launcher rows from `state.phone` in the apps mode after the name matches, and in the commands mode). Gallery pages PhoneBar, PhonePopout, PhoneLock, PhoneLauncher.
- **Send file** opens Files (`spectra-files app open`), whose "Send to <phone>" (PF1, Files' side) sends: the shell has no file chooser of its own (the portal's picker is Files', reached only by apps).
- **Run** opens the launcher at `>run` (the phone's commands; the popout lists five).
- **Messages** starts `spectra-phone app open` (the phone app's window, PS1).
- **From the phone app's `window` branch:** PB1's primary dot and the launcher's "3 unread" from `device.unread` (a count only), the verification key on the pairing card (`device.key`), and the 108 restart of a service of another build (`exe` in its `hello`). **Not built:** "Wi-Fi"/"Bluetooth" in the header (no link type). PF3's "Send to <phone>" in a file result's Tab actions: the launcher has no file results. A desktop without UPower has no battery entry on the lock, so no phone row there either.
- **Unreleased:** `spectra-phone-core` is a path dependency on the `.worktrees/phone-window` worktree and the flake input is `git+file:` of the local phone repo at `?ref=window`, until the phone repo is tagged; then the git tag (Cargo.toml in crates/phone-client and crates/spectra, flake.nix) and `tools/release bump shell phone <tag>`. Until then the Nix package of the shell does not build (the path is outside the flake).

**As built in Files (files branch `phone`; inferred rulings):** Files reaches phones only over spectra-phone's socket (its own copy of the v1 messages, no phone crate). Places: a phone shows under Devices while paired, in reach and browsable; one row before the first mount, then one per storage folder ("Pixel 8 · SD card"); out of reach it is gone like an unplugged drive, not greyed. Send: "Send to <phone>" per phone in the menu, key **`g s`** (PF1's `gp` is Places in Files), a pick list with several phones; folders left out. The task says only what is known: queued, "1 of 3 handed over", "handed to KDE Connect" (kdeconnectd reports no progress or delivery). Received files: kdeconnectd's own notification; Files' service runs only while a window is open.

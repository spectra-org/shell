# 178 Settings window: grouped rail with search, embedded accounts (SE2 + AE)
Status: accepted, building (you, 2026-12-11; S1 built on `settings-s1`) · Source: you (2026-12-11: "we have proper ui for a settings menu now where we can put in the same wifi, bluetooth, fingerprint and whatever too in", then "SE2 with search of SE1. AE. fingerprint is only in settings then, and doesnt need a row in launcher anymore. … bluetooth and wifi should link into settings, but i still want the quick menus we have in bar menus") + inferred (marked)

**Decision:** from the Settings board (`docs/designs/mockups/Settings.dc.html`).
- **One Settings window** on WV1's frame (173): rail, header, scrolling content, action band. Pages: Wi-Fi, Bluetooth, Fingerprints, Accounts, Devices (Connect pairing), About (version, active config, the welcome's checks). The welcome's steps and the pages share `WifiPanel`, `FingerprintPanel` and the frame.
- **SE2 rail:** grouped (Connections · Security · Accounts · About), each app's account its own row; **plus SE1's search** over pages, items (networks, devices, accounts) and config options by name (a config hit opens its read-only row).
- **AE:** each app's account page is embedded in Settings (the kit's `AccountsPage`), not a jump to the app.
- **Fingerprints live only in Settings:** the separate fingerprint window (171) goes; its launcher row goes; `spectra fingerprint enroll` opens Settings › Fingerprints.
- **Bar menus stay:** the Wi-Fi and Bluetooth quick popouts keep working as now and gain a link into their Settings page (inferred: a "Wi-Fi settings…" / "Bluetooth settings…" row at the bottom).
- **Config-owned values** show as read-only rows (lock, value, Nix option name, Copy); TOML key without home-manager. Option names come from the generated options, never typed in QML.
- Entry: launcher row "Settings" (and one per page except Fingerprints), `spectra settings [page]`.

**Flaws:**
- AE puts account passwords into the shell's process, and "Fill from vault" checks the requesting window's app id: the vault must accept the shell's Settings window for each app's accounts, or fill breaks there. The vault's own page cannot be embedded (its secrets stay in its processes): its row opens the vault.
- Every app's account UI change now also needs a shell bump.
- SE2 + search is the most machinery of the three rails.
- Wi-Fi passwords pass through the shell's process (as the popout today).

**Open:** names hide while sharing; volume, displays, power profile, DND left out for now.

**Building (you, 2026-12-11):**
- **No protocol change for accounts:** each app's accounts provider (CalendarAccounts/CalendarLink, MusicAccounts, NextcloudAccounts, …) reaches its service from QML, so the account pages work in the shell's process; the app clients report nothing new.
- **`[fingerprint] enable` stays:** it switches the Fingerprints page (S4) on and off; today it hides the rail row.
- **S0a:** the shell already runs as app id `spectra` (`//@ pragma AppId spectra` in shell.qml since the first public release), so the vault's fill (`spectra`/`spectra-*` classes, vault `crates/vault-core/src/config/fill.rs`) accepts the Settings window; nothing in the shell repo, its Nix or crates/hyprland matches `org.quickshell`.
- **S0b, not done:** linking nextcloud's and connect's QML (`shell/modules/nextcloud`, `shell/modules/connect`, `designs/minimal/nextcloud`, `designs/minimal/connect`) collides with the shell's own folders of the same names (the bar entries, ~50 files import them), and the apps' pages import `../../../modules/nextcloud` by that path. It needs the shell's own folders renamed first (inferred: `modules/nextcloud-bar`, `modules/connect-bar` or similar); left for S5/S6.
- **S1 (inferred):** opened through the daemon like the welcome: `{"type":"settings","page"}` bumps `state.settings.open` in the daemon's core part (`crates/spectra/src/settings.rs`), no feature crate of its own (the window is the shell's; the daemon only relays). Launcher rows "Settings", "Wi-Fi settings", "Bluetooth settings", "Devices", "Accounts" (the first app's page), "About Spectra". The global spectra:settings toggles it. The app rows have no open_in_new mark (AE embeds them; the vault row will open the vault). The frame fills the window (`PanelFrame.windowed`), no Back; the rail scrolls when long. The 171 fingerprint window and its launcher row stay until S4.

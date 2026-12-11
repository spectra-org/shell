# 178 Settings window: grouped rail with search, embedded accounts (SE2 + AE)
Status: accepted (you, 2026-12-11), not built · Source: you (2026-12-11: "we have proper ui for a settings menu now where we can put in the same wifi, bluetooth, fingerprint and whatever too in", then "SE2 with search of SE1. AE. fingerprint is only in settings then, and doesnt need a row in launcher anymore. … bluetooth and wifi should link into settings, but i still want the quick menus we have in bar menus") + inferred (marked)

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

**Open:** the app clients must report account names and states (protocol + release per app); names hide while sharing; volume, displays, power profile, DND left out for now.

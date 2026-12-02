# 107 Nix and home-manager first-class: typed options generated from the Rust config
Status: done (you, 2026-11-23; installed from the user's configuration) · Source: you (2026-11-23: "as this project grows, I'd like to install it in my configuration. Nix/home-manager configuration as a first-class citizen, and proper option generation for documenting the possible config settings") + inferred (marked)

**Decision:**
- **One source of truth: the Rust config types.** Every config type derives `schemars::JsonSchema` (doc comments become descriptions; serde names, enums and defaults come along; ranges as `#[schemars(range(..))]`). `spectra config schema [spectra|music|calendar|home]` prints a file's JSON Schema (also usable by editors, e.g. taplo).
- **Generated Nix options, checked in:** `spectra config nix <file>` (crates/spectra/src/schema/nix.rs) writes `nix/options/generated/{spectra,music,calendar,home}.nix`: `types.enum`, `ints.between`, `listOf`, `attrsOf`, `submodule`, descriptions, Spectra's default in the docs. `crates/spectra/tests/nix_options.rs` fails when they differ from the Rust types; `tools/nix-options/gen` regenerates them and `docs/options.md`.
- **Unset means Spectra's default (inferred):** every generated option is `nullOr <type>`, default `null`; the TOML holds only what you set, so a default changed in Rust never needs a Nix change. No free-form keys (typos fail at eval); `extraSettings` (raw TOML) is the escape hatch.
- **Checked at build time (inferred):** `programs.spectra.checkConfig` (default on) runs `spectra config check` on each generated file, so a value only `validate()` knows (a URL, a duplicate) fails `home-manager switch`, not the session.
- **home-manager module:** `programs.spectra.settings` (typed, config.toml), `music|calendar|home .enable/.settings` (typed, their own toml). Vault (105) joins when it is merged (its config type into `File::ALL`).
- **Services:** with `programs.spectra.services.manage = true` (default) each enabled piece is a systemd user unit, `spectra`, `spectra-music`, `spectra-calendar`, `spectra-home` (`Restart=on-failure`, part of graphical-session.target), and `SPECTRA_SERVICES=systemd` is set for them and the session; the daemon, the shell and the CLIs then start an app's service with `systemctl --user start spectra-<app>.service` instead of spawning it. `tools/dev` sets `SPECTRA_SERVICES=spawn` and keeps spawning.
- **Hyprland helper, never your hyprland.lua:** off by default (`programs.spectra.hyprland.enable`, you 2026-11-23); `programs.spectra.hyprland.binds` / `.layerRules` (the recommended set by default, every entry overridable or `null`) render `~/.config/spectra/hyprland.lua` (`require` it, or `dofile`) and a read-only `programs.spectra.hyprland.settings` in home-manager's Lua shape (`bind`, `layer_rule`) for `wayland.windowManager.hyprland.settings`, which is how your configuration assemble it.
- **Secrets:** only `*_file` / `*_command` options (strings, so a Nix path is never copied into the store); give them `config.sops.secrets.<x>.path` (sops-nix) or `config.age.secrets.<x>.path` (agenix). A warning names any `*_file` that points into /nix/store. Fits 106: accounts declared here are "managed by config".
- **NixOS module (optional):** `nixosModules.default`, `programs.spectra.system`: `recording` (gpu-screen-recorder's capability wrapper), `brightness` (i2c for ddcutil, the users' group), `steam.mangohud` (the 092 Steam override), `passkeys` (uhid udev rule, for the vault later).
- **Docs:** `nixosOptionsDoc` → `docs/options.md` (checked in; `nix flake check` fails when stale) and `packages.docs` (HTML + Markdown + JSON).

**Why:** one place to change a setting; Nix users get types, docs and errors at build time instead of a config_error at runtime.

**Flaws:**
- Ranges are written twice: in `validate()` and as `#[schemars(range)]` (only those annotated; `checkConfig` catches the rest at build time).
- A new config field needs a doc comment, or its option has no description (round 3 left only map keys without one).
- schemars is a new dependency of every config crate (two small crates, a few seconds of build once).
- Same-named types get numbered names in the generated files (`Account2`, `Kind2`): cosmetic.
- `[screenshot] after` takes a single string in TOML; the Nix option takes only a list.
- Under systemd a music service hand-over (`serve --take-over`, a new build) becomes `systemctl restart`: playback resumes paused, not seamless (inferred).
- `settings` was untyped before: keys that are not in the Rust types now fail evaluation; move them to `extraSettings`.
- A setting the Rust code reads but serde ignores (none known) would be missing from the options.

**Open:**
- Should `programs.spectra.hyprland.apply = true` write the binds into `wayland.windowManager.hyprland.settings` itself (off by default)? Today you merge `.settings` yourself.
- Vault (105) settings once it is merged. (106 is in: the options carry the accounts as optional, read-only in the app; the example declares none.)
- ~~Whether the shell's service should `Wants=` the app services or leave them to start on use.~~ Settled in 111: they start on use (no `[Install]`, never pulled in at login), and a service started while the keyring is still locked waits for it quietly.

**Round 3 (you, 2026-11-23, after installing it from their configuration; branch nix-module-3):**
- **NixOS `brightness.users`** now sets `users.groups.i2c.members`, not `users.users.<name>.extraGroups`: a list derived from `config.users.users` (e.g. every normal user) recursed into itself. Check `nixos-brightness-users` evaluates a real `nixosSystem` that derives the list that way. Any later group option (video, uhid) follows the same pattern.
- **Descriptions:** doc comments on the config types took the options without a description from 307 to 10 (`docs/options.md`); the 10 left are the keys of two maps (`[launcher.power.commands]`, `[wallpaper.modes]`) whose parent option is documented. The apps' `settings.enable` says what it turns on, and its documented default is `true` in the app's own file (inferred from the loaders, which insert `enable = true`), `false` as `[music]`/`[calendar]`/`[home]` in config.toml.
- **Volume globals:** `spectra:volume_up`, `volume_down` (the focused monitor's `[bar.audio] step`, up to its `max`), `volume_mute`, `mic_mute`; the OSD shows on each press (also at the limits). A volume step unmutes (inferred: as the user's `wpctl set-mute 0; set-volume` binds did). The Hyprland helper binds the four XF86 audio keys (`locked`, the two steps also `repeating`; new bind option `repeating`).
- **No account (106):** the services start cleanly with an empty own file (checked isolated: one status line each, no errors). Home's overview already shows its accounts page while not connected; the calendar window now does too while the service has no account (inferred, same as home).
- **Super-tap launcher:** not now (you: "I don't need it right now but it's definitely cool, consider it in future"); `caelestia:launcherInterrupt` stays a no-op. In AGENTS.md "Later".

**108 (2026-11-23):** a switch to a new package now takes effect by itself: the music unit reloads (`ExecReload = spectra-music handover`, `NotifyAccess=all`, `X-SwitchMethod=reload`; the new build becomes the main process and plays on, so the flaw "resumes paused" above is gone), calendar and home units restart (their unit names the store path), and the daemon replaces a service of another install. See 108-stale-builds.md.

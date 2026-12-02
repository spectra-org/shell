# 031 Autostart: home-manager module (milestone 3)
Status: done · Source: you ("do it") + inferred

**Decision:** The flake exports a **home-manager module** (`homeManagerModules.default`) and a **package**. Enabling it starts two user services under `graphical-session.target`, like your `caelestia.service`:
- `spectra-daemon.service` → `spectra daemon`
- `spectra-shell.service` → `qs -p <shell>` (after the daemon; both replaced by one `spectra` service in 058)

**Options:** `programs.spectra.enable`, `.package`, `.quickshell` (package), `.design` (default `"minimal"`), `.settings` (written as `~/.config/spectra/config.toml`).

**Key choice:** the package and Quickshell are built from **your** nixpkgs (the consumer's `pkgs`), never the flake's pin. This fixes the "EGL not available" mismatch for good (018).

**Coexists with Caelestia (015):** both can run at once. spectra has no bar or notification server yet, so nothing clashes. Its panels only appear in GAMING/SHARING.

**Flaws:**
- Wiring it into your configuration (flake input + enable) happens in another repo. I'll ask before touching it.
- The dev shell still pins nixpkgs by hand (018). The module doesn't care.
- `Restart=on-failure` on the daemon: a crash loop shows only in `journalctl --user -u spectra-daemon`. No UI tells you yet.
- Plain-build portability (018) is still untested. Only Nix is covered.
- **Rust edition 2024** needs rustc ≥ 1.85, so a consumer on nixpkgs older than ~25.05 fails at build time. Fine for you (unstable).
- Restart-on-change relies on home-manager restarting changed units (`systemd.user.startServices`, which defaults to on in recent HM; your configuration don't override it). If it's ever off, run `systemctl --user restart spectra-daemon` after config changes.
- Stop any hand-started `cargo run -- daemon` / dev `qs` before enabling. Otherwise the service hits "already running" and retries every 5s.

**State (2026-10-23):** module built, reviewed and `nix flake check`-tested. **Not enabled:** you declined the configuration edit for now. To enable it later, add the flake input, import `inputs.spectra.homeManagerModules.default`, and set `programs.spectra = { enable = true; settings.monitors.comms = "DP-3"; };`. Real home-manager evaluation is only proven once you do.

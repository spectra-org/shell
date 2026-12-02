# 018 Packaging
Status: done · Source: you

**Decision:**
- **Main:** a home-manager module (shell + daemon + user service).
- **NixOS module:** only for things that truly need system level.
- **Plain build:** the project also builds without Nix (`cargo build` + QML files), so other distros can package it.

**Things likely to need system level (NixOS module):**
- Lockscreen: PAM config (`/etc/pam.d`)
- Automations that need root: CPU governor, power profiles. Use polkit / power-profiles-daemon / gamemode rather than a root daemon.

**Flaws:**
- A home-manager module is still Nix-only. Real distro portability depends on the plain build staying first-class. Test it.
- The daemon runs as your user, so any root action must go through an existing system service. Never write a privileged helper.

**Open:** Does the shell need its own lockscreen? (see gaps.md)

**Learned (2026-10-23):** the dev shell's nixpkgs must match the system's. Otherwise `qs` fails with "EGL not available" (Mesa mismatch). Today the lock is pinned by hand to the system revision. Options: re-pin on each system update, or have the flake follow the system nixpkgs (decide with the home-manager module).

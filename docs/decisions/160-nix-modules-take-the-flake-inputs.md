# 160 Nix: the flake's modules build from its inputs (overrides reach them)
Status: done (a bugfix, 2026-12-04; shell v0.9.0) · Source: you (hit it testing files `picker-2`: `nixos-rebuild --override-input spectra/files …` still built the pinned files; gaps.md Later "nix: overrides reach the home-manager and NixOS modules") + inferred (how)

**Decision:** `homeManagerModules.default`, `spectra-shell` and `nixosModules.default` are `nix/modules/{home,home/shell,nixos}/all.nix` applied to the flake's inputs (their outPaths); `all.nix` takes `sources` (repo -> tree), imports the kit's and the apps' modules from it and hands it to the shell's parts as the module argument `spectraSources` (the kit's settings lib and wrap-desktop, the music package, the shell's workspace, QML kit and shell files). The `default.nix` files apply the same `all.nix` to `nix/sources.nix` (flake.lock read directly) for a path import without the flake. The shell part carries `key = "spectra-shell"`, so `default` plus `spectra-shell` stay one module. Every output name and option is unchanged. Check: `nix/tests/hm-module/sources.nix` (the kit and files moved to other store paths: their options are declared from there, `spectraSources` is the given set).

**Why:** a module that reads flake.lock itself never sees `--override-input`; testing a branch needed a `programs.spectra.files.package` line.

**Flaws:** the apps' own modules still build from their own flake.lock (an override of `spectra/kit` reaches the shell's module, not music's package built inside music's module). `nixos/brightness.nix` no longer imports the kit's common module itself (`all.nix` does; it was never exported alone).

**Open:** the same in the apps' repos (their modules taking the kit from their flake's inputs), if an override of the kit through the shell ever matters.

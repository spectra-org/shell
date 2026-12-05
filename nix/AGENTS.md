# nix: notes for agents
Read the root AGENTS.md first; this file adds the rules for the flake, the packages and the modules. Tier: stable.

## Rules
- Keep every flake output name stable (users' configurations consume them).
- Runtime tools ship inside the packages (makeWrapper PATH) and the dev shell; never ask the user to install system packages.
- After changing a Rust config type: `tools/nix-options/gen` (rewrites `nix/options/generated/*.nix` and `docs/options.md`; `crates/spectra/tests/nix_options.rs` and `nix flake check` fail until you do), commit both. New files: `git add -N` first, a flake sees only tracked files.
- Module layout (142): one file per option subtree, its options and config together; `default.nix` files only import. `nixosModules.default`/`homeManagerModules.default` import everything; each part (`spectra-shell`, `spectra-<app>`, the apps' NixOS parts) must also evaluate alone (`nix/tests/hm-module/apps.nix`, `nixos.nix`). An app's modules go in `apps/<app>/nix/home|nixos/`, shared helpers in [`kit: nix/modules/lib`](https://github.com/spectra-org/kit/blob/master/nix/modules/lib). Renaming an option: a hard rename, no `mkRenamedOptionModule` or other alias while Spectra is pre-release (142). Import parts by path (the flake's outputs wrap paths), so a part next to `default` dedups; the shell part, built from `all.nix`, dedups by its `key`.
- Other repos' trees in a module come from `sources` (160): `all.nix` takes them (the flake passes its inputs, `default.nix` `nix/sources.nix`), the shell's parts read them as `spectraSources`; never `import ../sources.nix` in a module, or `--override-input` misses it.
- Wrapping a package's programs and .desktop entries: [`kit: nix/modules/lib/wrap-desktop.nix`](https://github.com/spectra-org/kit/blob/master/nix/modules/lib/wrap-desktop.nix), never a new copy.
- Never write the user's own files from a module: `programs.spectra.hyprland` writes `~/.config/spectra/hyprland.lua` only, never their hyprland.lua.
- Cargo steps in CI are flake checks, never plain `nix develop -c cargo` steps (cargo in the runner's checkout can't run build scripts).
- Keep `crane` in flake.lock (the home-manager path reads it, `nix/crane.nix`).
- Versions (129): each package reads its unit's Cargo.toml (`(lib.importTOML ../crates/<x>/Cargo.toml).package.version`), never a literal; the dependency builds of `workspace.nix` see our own crates as 0.0.0 (a laundered `Cargo.lock`, `cleanCargoTomlFilter` dropping `package.version`), so a release bump does not rebuild third-party crates. Check after touching it: bump a crate version, `nix path-info --derivation .#spectra-workspace.deps` must print the same path.
- One build for `cargo build` and `cargo test`: a feature only in `[dev-dependencies]` or a proc-macro member without `debug = false` builds every crate twice (check with `ls <target>/debug/deps/*.rlib`).

## Gotchas
- `nix/workspace.nix` gives the Rust build only Cargo files, `crates/`, `apps/` (minus shell/ and nix/ and Markdown) and `nix/options/generated`: tests that read docs/, shell/ or the flake skip themselves there.
- The VM checks (`vm-music-switch`, `vault-fido-helper`, `vault-passkeys`) are the only place uhid and a real systemd user manager run; uhid ONLY in VMs.
- If `qs` says "EGL not available", the flake's nixpkgs is out of step with the system's: re-pin it (018).

## Live test
1. `nix flake check` (or `nix flake check --no-build` for eval only).
2. `nix build .#default .#docs` and the app packages you touched.
3. A switch with a running service: `nix develop -c spectra-org/music/tools/build-test/run.sh [service|app]` (two installs in temp dirs, private bus, Xvfb); music during a switch: `nix build .#checks.x86_64-linux.vm-music-switch`.

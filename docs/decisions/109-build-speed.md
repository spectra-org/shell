# 109 Build speed: one build for build and test, less debug info, mold, one Nix build
Status: done (merged 2026-11-23; round 2 merged 2026-11-24) · Source: you (2026-11-23: "this project takes so incredibly long to compile every time; I'm sure it doesn't need SO MUCH code") + inferred (the measures)

**Decision:**
- **Measure first:** numbers, critical path and the code-size report were taken before building (not published).
- **`cargo build` and `cargo test` share one build (inferred):** every workspace crate was compiled twice (spectra-macros got a different profile as a test's host dependency; zbus had `p2p`/`proxy` only in dev-dependencies). Fixed in Cargo.toml; a test build after `tools/dev`'s build now compiles only the test harnesses.
- **Dev profile (inferred):** `debug = "line-tables-only"` for workspace crates (backtraces keep file:line), none for dependencies. Debug binaries 301 MB → ~100 MB, target dir 14 GB → ~5.5 GB. To step through code in a debugger, set `debug = true` locally.
- **mold in the dev shell (inferred):** links in a fraction of GNU ld's time; incremental rebuilds of a leaf crate 3 s → under 1 s. Dev shell only (`CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_RUSTFLAGS`); the Nix packages link as before.
- **One integration test binary** for crates/spectra (`tests/all.rs`; a new test file needs a `mod` line there, a test fails otherwise).
- **Nix: one workspace build (inferred):** `nix/workspace.nix` builds the four binaries and runs the tests once; `default`, `spectra-music`, `spectra-calendar`, `spectra-home` copy their binary and add QML/wrappers. Its source has no QML, so a shell-only change rebuilds no Rust (303 s → 6 s); the QML checks (`qml` tests, scroll views) run only in the dev shell.

**Why:** the slow parts were repeated work (test and build twice, four Nix builds, Rust rebuilt for QML edits) and heavy debug info, not the amount of code.

**Flaws:**
- A Rust edit still rebuilds every dependency in Nix (no dependency cache; crane is the next step, plan item 1). Round 2 (crane) fixes it.
- `nix build .#spectra-music` alone now builds all four binaries (~3 min cold).
- Dev builds carry only line tables: no local variables in gdb/lldb without `debug = true`.
- `p2p`/`proxy` are now compiled into the notifications and music binaries (a few hundred KB, unused at run time).
- mold must stay in nixpkgs; outside the dev shell cargo links with the default linker (works, slower).

**Open:**
- ~~Crane for a Nix dependency cache~~ built in round 2 (addendum below).
- Split spectra-accounts (plain vs runtime) so the core crates stop waiting for the keyring stack; split music-service (33k lines, the longest unit).
- A shared app kit (launch, paths, config source/watch, serve loop, CLI control, client spawn): ~2,500 lines less (plan).
- Replacing clap: ~0 s wall time on a clean build (measured); only when the CLI is touched anyway.

**Addendum (2026-11-24, round 2, you: "start the crane idea"; branch `crane`, merged 2026-11-24): Nix dependency cache with crane.** Status of this round: done (merged 2026-11-24). Details and numbers in the plan's "Round 2".
- `crane` is a flake input (no inputs of its own). `nix/workspace.nix` builds the dependencies once per Cargo.lock (`buildDepsOnly`, crane's dummy sources), then only our crates; the four packages copy their binary as before. Same nixpkgs rustc/cargo, `--locked`, `--workspace` everywhere (one feature set). Source: you (crane) + inferred (the layout).
- **Tests and clippy are flake checks now (inferred):** `workspace-tests`, `workspace-clippy`, in the dev profile on a second dependency build (`spectra-workspace-dev-deps`), as `cargo test`/`cargo clippy` in the dev shell. The package build runs no tests any more.
- **home-manager without flake inputs (inferred):** `nix/crane.nix` fetches the crane revision pinned in flake.lock when no input is passed, so the module's `pkgs.callPackage` gives the same derivations as `nix build .#default`.
- Numbers: a Rust edit 135 s → 40 s for all four packages; edit → `nix flake check` ~135 s → ~65 s; QML-only edit 6 s as before.

**Flaws (round 2):**
- A home-manager switch (or `nix build`) no longer runs the tests: a broken test only shows in `nix flake check`, CI or the pre-push hook.
- Two dependency target dirs in the store per Cargo.lock (162 MB + 198 MB compressed); old ones stay until a GC.
- The fallback fetch in `nix/crane.nix` downloads crane from GitHub once when Spectra is used without its flake (the flake input path is the same store path, so with the flake nothing is fetched twice).
- `--workspace` also builds members no package ships (today none; with the vault merged its crates build, and its tests run in `workspace-tests`: they must pass in the sandbox, or get a skip).
- Binaries ~0.2 MB larger (longer vendored paths in dependency panic messages).

**Open (round 2):** ~~the vault package could copy `spectra-vault` from `spectra-workspace`~~ done on vault-entra (2026-11-24): `spectra-vault` and `spectra-fido-helper` copy their binary from `spectra-workspace`, the VM checks take their test examples from its `examples` (dev profile, on the dev dependency build); cargo-nextest; the release build of our crates (~40 s) is the new floor (split music-service).

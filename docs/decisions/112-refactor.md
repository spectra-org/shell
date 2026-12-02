# 112 Refactor: 079 in phases, starting with the service kit
Status: phases 1–4 done (merged 2026-11-24), later phases accepted · Source: you (2026-11-24: "we talked about refactoring this repo more thoroughly and never did that — get started on that right away on a worktree, and properly use pre-commit format, and don't spam stupid comments everywhere — I noticed that especially in the nix dir") + inferred (the order)

**Decision:** 079's plan runs now, as pure refactors (no behaviour change: same tests, VM checks, gallery renders), in the phases of 079's plan. This branch (`refactor`) does phases 1–4:
1. **Comments:** only ones that say why (constraints, workarounds and their reason, safety). No history ("round 3 changed …"), no decision chatter or dates, no restating the code; one header line per Nix module at most. Rule in AGENTS.md.
2. **Service kit** (`crates/servicekit`, `spectra-servicekit`): paths, launch/spawn, config source and its watch, the one-service-per-socket lock, atomic writes, the shutdown signal, the client side's hello/bye, the CLI's control connection. Music, calendar and home use it; the per-app copies go.
3. **Checks:** `crates/spectra/tests/architecture.rs` fails on a non-test file over 500 lines and on forbidden imports, with a ratchet allowlist (it may only shrink); the worst files split into domain folders.
4. **Whole-repo format** (`tools/format-all`) as one commit, listed in `.git-blame-ignore-revs`.

Later phases (own branches; order, done criteria and checks in 118): 079's R1–R9 (core without feature names, the `Feature` trait and registry, state slices, routing, config and CLI per feature, Cargo features) and Q1–Q6 (generic `Daemon.qml`, platform/kit, nested design, slots and parts, big QML files split, design inheritance).

**Why:** the parked plan never started; the apps copied the same plumbing three times (~2,500 lines, 109); comments had become a changelog.

**Flaws:**
- Branches open now (`vault-entra`, `vault-app`) conflict in moved files. Mitigated: `apps/vault` and the vault crates are not touched here; **the vault moves onto the kit on its own branch** after this merges.
- Removing history comments loses the "why it is like this" pointer when it was only in the comment; the decisions keep the history.
- The format commit touches every file once; blame skips it via `.git-blame-ignore-revs` (`git config blame.ignoreRevsFile .git-blame-ignore-revs`).

**Built (branch `refactor`, merged 2026-11-24 together with music-discs):**
- Comments: ~1,100 files, net −520 lines; option docs regenerated; AGENTS.md's per-feature run notes moved verbatim to `docs/running.md`.
- Kit: the apps lost ~1,400 lines of copies (−1,716 / +302); the kit is ~980 lines with its tests. Not in the kit yet (different per app): the serve loops, the clients' fan-out, the accounts side, music's CLI link.
- Checks: `crates/spectra/tests/size_imports.rs` + `tools/arch-allow.txt` (8 big files left: `crates/spectra/src/main.rs`, which the vault branches touch, and 7 QML files for Q5).
- Format: qmlformat rounds hex object keys (`shell/modules/windows/keymap.js` excluded).

**Open:**
- When R1/R2 start (they touch `crates/core` and `crates/spectra` everywhere; best when few branches are open).

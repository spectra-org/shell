# 129 Versions and releases
Status: accepted (you, 2026-11-26: "go"); first slice built on branch `versioning` (cliff.toml, tools/release, Nix versions, 0.2.0) · Source: you (2026-11-26: "everything depends on spectra-workspace, all is v0.1.0 no matter the changes; let's have a process that makes more sense"; then "go") + inferred (everything below)

**Decision:** every unit has its own semver version, bumped from its commits by git-cliff behind a `just release` the user confirms; tags per unit; Nix reads each version from the unit's Cargo.toml. No registry publishing, no pushes by agents.

## What gets a version
- **Per unit** (117): each app (`music`, `calendar`, `home`, `vault`, `theming`, `browser`), each kit crate, and Spectra itself (daemon, CLI, feature crates and `shell/` as one unit, since they ship together and the QML is hot-loaded from the same tree). One project version rejected: a vault fix would "release" music, and 117 wants each unit publishable alone.
- **Protocol versions stay separate** (117 rule 3): the `version` in a `hello` or shared file is a wire integer, bumped only when a reader breaks. The package version says what the unit offers; the changelog names the protocol bump, and a unit's README lists the protocol versions it speaks. Never derive one from the other.
- Feature crates and `*-core`/`*-client` crates inside a unit follow that unit's version (one `version` in the workspace table is not used; see Nix).

## Scheme
Semver per unit. **Breaking** (major, or minor while 0.x) means a user or a linked unit must change something:
- **Config:** a key removed, renamed or with a changed meaning/default that changes behaviour (generated options in `nix/options/generated/` diff shows it); a new key with a default is minor.
- **Protocol:** a bumped wire version (the old reader refuses); an added optional field is minor.
- **CLI:** a command, flag or output format scripts rely on (`spectra status --json`).
- **QML API for linked kits** (the QML kit, 117): a component or property apps link removed or renamed; a new one is minor. Kits also: Rust public API of the kit crates.
- Everything else: fix = patch, feature = minor.
- **Pre-1.0:** minor = may break, patch = never breaks. 1.0 is cut per unit when the user calls its config and protocol stable (the units.md tier "stable" is the natural gate; experimental/parked units stay 0.x).

## Bumps and changelogs
- **Commit scopes per unit**, conventional style: `music: fix gapless tick`, `vault!: rename key` (or a `BREAKING:` footer), `feat(music)` also accepted. The repo already writes `unit: subject`; the scope is that prefix, so no habit change except `!` for breaking and `fix`/`feat` only where it matters (`feat:` and `fix:` optional: unprefixed = patch, `!` = breaking, a decision commit `NNN:` = no bump, docs and `tools:` = no bump). A path rule backs the scope: a commit touching only `apps/music/**` counts for music even if its prefix is wrong.
- **Tool: git-cliff** (nixpkgs `git-cliff` 2.14.2, MIT/Apache; checked). Why: reads the history we already have, supports `--include-path` per unit (so changes are found by folder, not just scope), `--bump` computes the next version, writes per-unit `CHANGELOG.md`, one `cliff.toml` with a per-unit override. release-plz and knope want Cargo/GitHub or their own config and PR flows; an own script means maintaining a parser. Cost: a small `tools/release` fish-free sh script glues it (reads `units` list from `unit.toml`, writes `version` into Cargo.toml, runs `cargo update -w`, commits).
- Changelog entries come from commit subjects; a decision commit adds its `NNN` as a link. No hand-written changelog.
- Shared-dependency rule: a kit's breaking change bumps the kit, and the dependent units get a patch/minor "bump kit" line in the same release run.

## Tags and flow
- **Tags `<unit>-v<semver>`:** `music-v0.3.0`, `spectra-v0.5.1`, `theme-file-v0.2.0`. Annotated, local.
- **master is release-ready** (a merge means the user tested it). `just release` (no args) previews: per unit with commits since its last tag, the proposed version, the bump reason (breaking commits listed first) and the changelog diff. `just release music` or `just release --all` applies it on a branch `release-<date>`: version bump commit(s) `music: release 0.3.0`, changelog, tags. The user says "merge"; the tags are created only after the merge (fast-forward), by the same command's second step. Agents may run the preview, never the apply, never a push.
- Prek/CI check: every unit's `Cargo.toml` version equals its latest tag or is ahead of it by an unreleased changelog; `units_map.rs` shows the version in docs/units.md (generated).

## Nix
- `nix/package.nix:36` has a hard `version = "0.1.0"`. Change: each package reads its own `Cargo.toml` (`(fromTOML (readFile ../apps/music/Cargo.toml)).package.version`, or crane's `crateNameFromCargoToml`); the shell package reads Spectra's. Dev builds append `+<shortrev>` (`self.shortRev or "dirty"`).
- **Crane's shared deps build still works:** `spectra-workspace` caches third-party dependencies, which are keyed by the lockfile, not by our crates' versions; crane replaces our crates with dummies, so bumping one version only changes `Cargo.lock` lines for our own crates. Check on the slice: bump one crate, confirm `spectra-workspace` is not rebuilt (same store path). If `Cargo.lock` churn invalidates it, set `cargoVendorDir`/filter the lockfile (nix/AGENTS.md rules stay).
- **Flake output names stay stable** (110: users' configurations consume them); only `.version` and `.name` suffixes change.
- **Configuration pin:** keep `inputs.spectra.url` on the branch (`master`, release-ready, nothing breaks) as the default; a pinned unit uses `?ref=refs/tags/music-v0.3.0` only for the unit's own flake after a split. One flake with several unit tags means a tag pins the whole tree at that commit, so tags are a changelog marker now, a pin later. Say so in the README.

## Starting point
Everything to **0.2.0** now (not 1.0: configs and the QML kit still move; 0.1.0 means "never counted"). One `chore: versions` commit, tags `<unit>-v0.2.0` after the merge. Units the user already uses daily (music, vault) go to 1.0 only when asked.

## Migration and first slice
1. **Slice (S):** `cliff.toml`, `tools/release` preview only (no writes), `just release`; run it on music alone over the existing history to see whether the scopes and path rule give sensible output. Nothing else changes.
2. Per-unit `version` in each unit's own `Cargo.toml` (replace `version = "0.1.0"` literals; apps' crates inherit their app's version via a per-app `[workspace.package]`-less single value, or just repeat it: the check keeps them equal).
3. Nix reads the versions (above); verify the `spectra-workspace` path is unchanged.
4. Apply step, tags, `units_map.rs` version column, prek/CI check.
5. 0.2.0 bump and the first tags.

**Flaws:** a monorepo tag pins everything, so per-unit tags are bookkeeping until a split (117's dry run). Scope-by-prefix depends on discipline; the path rule catches slips but not cross-unit commits (they count for every unit touched, noisy). A kit bump forcing patch bumps in dependents is churn; maybe only when the API used changed. Repeating one version across a unit's several crates is a sync chore (the check enforces it). git-cliff does not write Cargo.toml, so the glue script is ours to maintain. Per-unit semver for QML API is a judgement call, nothing checks it (the architecture test could list linked components later).
**Defaults taken (my recommended answers; overrule any):** feature crates share Spectra's version; start at 0.2.0 (the browser stays 0.1.0: its signed xpi is per version, bump it together with `tools/browser-ext/sign.sh`); the user runs `just release tag` after the merge (agents never tag); no required `feat:`/`fix:` words (path rule plus `!`); no crates.io until a split.
**Built:** the tool splits the work: git-cliff writes the changelogs (`cliff.toml`, one `--include-path` set per unit), `tools/release/release` decides the bump (breaking > feat > patch since the unit's last tag, else since the commit that last changed its version) and edits the versions. Dependents' "bump kit" patches are not automatic yet.
**Open (still):** whether Spectra's feature crates deserve their own versions (recommend no); 0.2.0 vs 1.0.0 as the start (recommend 0.2.0); whether the apply step creates tags itself after merge or the user does (recommend `just release --tag` after merge); whether `feat:`/`fix:` words become required (recommend no, path + `!` is enough); whether to publish kits to crates.io at a split.

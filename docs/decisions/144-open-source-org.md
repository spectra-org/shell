# 144 Open-source release: an org with grouped repos
Status: accepted (you, 2026-11-30: "kit one repo. go"; 2026-12-01: "spectra-org then, go"); phase 1 (audit) done, recommendations approved · Source: you (2026-11-30: "properly open source released as org with subrepos"; GitHub mainly, open to another forge such as your Forgejo; grouped repos; fresh history; decisions, agent briefs and mockups public) + inferred (the repo list, the phases, the flaws); phases 2 and 3 done (merged 2026-12-01); phase 4 (publish) on hold until the owner does it (you, 2026-12-01: "ill do them later"), default branch `master` (you); phase 4 and 5 in detail: 150

**Decision:** Spectra moves from one private repo to the public GitHub org `spectra-org` (`spectra` is taken on GitHub and Codeberg) with about seven repos, each its own flake and Cargo workspace. The private repo stays as the archive, with full history; the public repos start with one clean commit each. Supersedes 117's "no split now"; 117's unit rules are what makes the split possible.

**Repos:**
- `shell` (you: short repo names under the org): daemon, CLI, feature crates, `*-client` crates, `shell/`, share-picker, the full HM/NixOS module (`default`: everything, pulling the app flakes as inputs).
- `kit` (one repo, you): the Rust kits (`rt`, `macros`, `secret`, `accounts`, `qsapp`, `build`, `servicekit`, `theme-file`) and the QML kit (079 Q2: what the apps link out of `shell/` today moves here first).
- `music`, `calendar`, `home`, `theming`: one per app.
- `vault`: the vault and the browser extension (its only client).
- `.github` (org profile, shared issue templates, SECURITY.md).

**How they connect:** apps and `shell` depend on `kit` by Cargo git dependency pinned to a tag, and by flake input; `shell` takes each app's `*-core` crate the same way. A dev script sets local `[patch]`/`--override-input` so a change across repos can be built before anything is tagged.

**Forge-neutral:** CI stays one `nix flake check` per repo, with the same job as `.github/workflows` and `.forgejo/workflows`; flake inputs use `git+https://` URLs, so a mirror on another forge builds without GitHub; mirrored as `spectra/*` on your Forgejo.

**Phases:**
1. **Audit (before anything leaves the machine):** secrets scan (gitleaks), then personal data: names, hosts (the owner's forge), emails, monitor names, paths, your servers, incident notes, quotes in decisions. Scrub or rewrite; you approve the list.
2. **Prepare in the monorepo:** the QML kit tree; per-repo README, LICENSE (GPL-3.0, 014), CONTRIBUTING, SECURITY.md (vault: report privately, no audit yet), AGENTS.md per repo without personal setup; issue templates; extension ID (`browser@spectra.local` → an org-owned ID; a new AMO listing).
3. **Split dry run:** an export script builds each repo's tree from the monorepo into a scratch dir and runs `nix flake check` there with the others as local inputs. Repeat until all seven pass.
4. **Publish:** create the org, push the initial commits, tag the current versions, set up the mirror(s). From then on development happens in the public repos.
5. **Workflow after:** AGENTS.md and tools (release, units map, options gen) per repo; the units map and decisions index live in `shell`.

**Flaws:** the single crane build (109) and atomic cross-repo changes are gone: a kit change is now a tag plus a bump in each dependent. Seven CI setups. The name: `github.com/spectra` is taken and "Spectra" is a common name; the org is `spectra-org`. A new extension ID loses the current AMO listing's users (only you). The vault going public invites scrutiny of its crypto before any review.
**Open:** CI runners need KVM for the VM checks (`nix/tests/vault-*.nix`, `nix/vm/music-switch.nix`): GitHub's hosted Linux runners have it once the udev rule in `.github/workflows/ci.yml` opens `/dev/kvm`; a Forgejo runner needs it too (or a `--no-build`/skip for those checks); the hosted runner's ~14 GB free disk may be tight for the whole workspace plus VMs. Whether `theming` is useful without Spectra enough to get its own README pitch; when to publish (before or after 1.0).

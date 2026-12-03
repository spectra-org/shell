# 152 Releases from tags: a pushed tag becomes a GitHub Release
Status: accepted (built on branch `release-workflow` in `.github` and every code repo; runs only on GitHub) · Source: you (2026-12-03: "yes 1 is good idea", to the proposal that a tag creates a release with its changelog, because the demo video (151) and the docs (147) need releases) + inferred (the reusable workflow, the notes fallback, "latest", the demo call, Forgejo)

**Decision:** pushing a `v<x.y.z>` tag to a Spectra code repo (kit, music, calendar, home, theming, vault, shell) makes its GitHub Release. Each repo's `.github/workflows/release.yml` (on the tag push, and `workflow_dispatch` with a `tag` to backfill a tag pushed before) calls the one reusable workflow `spectra-org/.github/.github/workflows/release.yml@master`, which:
- takes that version's section of the repo's `CHANGELOG.md` at the tag (git-cliff's `## 0.7.5 - 2026-12-02` heading, up to the next `## `) as the notes; no section, an empty one or no file gives one line pointing at `CHANGELOG.md`, not a failure;
- creates the release (`gh release create --verify-tag`), or, when it exists, refreshes its title and notes (`gh release edit`; assets such as the demo video stay): idempotent, one run per tag at a time;
- marks it "latest" only when it is the repo's highest `v<x.y.z>` tag, so backfilling an older tag does not move "latest";
- has `contents: write` and nothing else (callers: `permissions: {}`, the calling job `contents: write`).

**The demo video (151):** a release made with `GITHUB_TOKEN` starts no other workflow, so `demo.yml`'s `release: published` would never fire. `demo.yml` is now `workflow_call` (and still `workflow_dispatch`, by hand for any release), and the shell's `release.yml` calls it as a job after the release, only for `vX.Y.0` tags (the patch rule lives there now; `demo.yml` records what it is given). The docs dispatch (`DOCS_DISPATCH_TOKEN`) is passed to the call explicitly and works as before.

**Forgejo:** the repos are pull mirrors there (144, 150): releases and the demo are made on GitHub only; no Forgejo release workflow. The shell's `.forgejo/workflows/demo.yml` is dropped (it waited for a release a mirror never makes).

**Tools and docs:** `tools/release tag` says that the pushed tag makes the release; each repo's `AGENTS.md` release line, the `.github` repo's `CONTRIBUTING.md`.

**Flaws:** the reusable workflow is pinned at `@master` of `.github`: a change there reaches every repo's next release at once, untested (a tag pin would cost a bump per repo); the notes are git-cliff's lines as they are (short commit ids, unit prefixes), no prose; nothing checks that `CHANGELOG.md` has the tag's section before the tag is pushed (the fallback line hides a forgotten `tools/release apply`); all of it runs only on GitHub and was checked locally with actionlint and the notes step against every repo's real changelog, not run; a release by hand in the GitHub UI still makes no video (by hand: `gh workflow run demo -f tag=…`); the docs site's repo has tags but no `release.yml` (its pages build from the shell's tags, not its own releases).

**Open:** whether the docs site's own tags should get releases; whether Forgejo's `.forgejo/workflows/ci.yml` copies are still wanted on pull mirrors (whether your Forgejo runs Actions on a mirror sync was not checked; kept, they are harmless); a draft or prerelease step (none now: a tag is the release).

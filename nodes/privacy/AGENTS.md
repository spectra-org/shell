# privacy node: notes for agents
Read the root AGENTS.md, crates/sharing/AGENTS.md and crates/rules/AGENTS.md first. Tier: experimental.

## Rules
- Bridge, don't own: share detection stays in `crates/sharing`, what a share hides in `crates/rules`, the mic block in `shell/modules/privacy` (PersistentProperties survive a reload; a node object does not).
- `privacy@1` carries app names only: never a window title, a track or a file name (009).
- The share chip must stay visible while sharing (101): change `PrivacyBar`, `SharingBar` or `host.shareAt` only with `ShareIndicator`, `PrivacyChips` and `SceneBarClose` rendered.
- A gallery case is a contract scenario (`contracts/privacy/fakes/`) or a pinned state, never a prop on a view.

## Live test
1. `nix develop -c cargo test -p spectra-contracts` and `-p spectra --test all graph`.
2. `nix develop -c tools/privacy-test/run.sh`.
3. Gallery: `PrivacyChips`, `ShareIndicator`, `SharePrivacy`, `SceneBarClose`, `SceneShareClose` (`GALLERY_SCALE=2`).
4. `nix develop -c tools/privacy-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra).

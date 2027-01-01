# modes node: notes for agents
Read the root AGENTS.md and crates/rules/AGENTS.md first. Tier: experimental.

## Rules
- The node only follows the engine (`ModeStatesChanged`) and sends the client's `mode` message; mode logic stays in `crates/rules/src/engine/`.
- A reason never carries data from a feature (a window class, a file name): the words and a rule's name only.
- The bar's share chip must stay visible while sharing (101): change the pill or `host` only with `ShareIndicator` and `PrivacyChips` rendered.
- What `Spectra.Design.Minimal` exports is listed once, in `shell/designs/minimal/extras.toml`; after changing it run `tools/design/gen` (the shell's and the gallery's qmldirs).

## Live test
1. `nix develop -c cargo test -p spectra-rules` and `-p spectra --test all graph`.
2. `nix develop -c tools/router-test/load.sh`.
3. Gallery: `Bar`, `ShareIndicator`, `PrivacyChips`, `SceneBar` (`GALLERY_SCALE=2`).
4. `nix develop -c tools/modes-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra): `spectra mode` changes the pill, the share chip opens its card, `spectra graph`.

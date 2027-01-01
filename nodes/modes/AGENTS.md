# modes node: notes for agents
Read the root AGENTS.md and crates/rules/AGENTS.md first. Tier: experimental.

## Rules
- The node only follows the engine (`ModeStatesChanged`) and sends the client's `mode` message; mode logic stays in `crates/rules/src/engine/`.
- A reason never carries data from a feature (a window class, a file name): the words and a rule's name only.
- The bar's share chip must stay visible while sharing (101): change the pill or `host` only with `ShareIndicator` and `PrivacyChips` rendered.
- The extras import list exists twice: `shell/designs/import/Spectra/Design/Minimal/qmldir` (the shell) and `tools/gallery/plugin-import/...` (the gallery). A folder added to one only loads in the shell and not in the gallery.

## Live test
1. `nix develop -c cargo test -p spectra-rules` and `-p spectra --test all graph`.
2. `nix develop -c tools/router-test/load.sh`.
3. Gallery: `Bar`, `ShareIndicator`, `PrivacyChips`, `SceneBar` (`GALLERY_SCALE=2`).
4. `nix develop -c tools/modes-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra): `spectra mode` changes the pill, the share chip opens its card, `spectra graph`.

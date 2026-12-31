# clock node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the clock node. Tier: experimental.

## Rules
- The reference view for users' nodes: imports `Spectra`, `Spectra.Design` and QtQuick only, never a relative path into shell/; no extras.
- The time comes from `Spectra.now`, never a Timer of its own (a timer's delay stops during sleep; `WallClock` reads the wall clock every second).

## Live test
1. `nix develop -c cargo test -p spectra --test all graph` (the view's node.toml and the design@1 check).
2. Gallery: `Bar`, `SceneBar`, `HomeBar` (`GALLERY_SCALE=2`): the clock as before.
3. Shell load check (tools/sandbox, `SPECTRA_LOCK_PREVIEW=1`, ~6 s): no QML error, the bar's clock shows.

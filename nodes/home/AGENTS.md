# home node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the home node. Tier: experimental.

## Rules
- No contract for Home Assistant data: a view reads it in qs from the home package (`crates/home-client/AGENTS.md`).
- The entry and popout themselves live in the home repo (`shell/designs/minimal/home`); these files only place them.

## Live test
1. `nix develop -c cargo test -p spectra-contracts -p spectra`.
2. `nix develop -c tools/router-test/load.sh`: the views load, views@1 lists them.
3. Gallery: `HomeBar`, `HomePopout`, `SceneHomeBarLook`, `AppsNoAccount`.

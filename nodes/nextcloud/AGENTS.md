# nextcloud node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the nextcloud node. Tier: experimental.

## Rules
- Nothing of the sync goes into a contract or to the daemon (`crates/nextcloud-client/AGENTS.md`).
- Never contact a real Nextcloud: fakes only (`tools/gallery/pages/FakeServices.qml`).

## Live test
1. `nix develop -c cargo test -p spectra-contracts -p spectra`.
2. `nix develop -c tools/router-test/load.sh`: the views load, views@1 lists them.
3. Gallery: `Nextcloud`, `BarDesktopEnd`, `BarLaptopEnd`.

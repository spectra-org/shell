# connect node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the connect node. Tier: experimental.

## Rules
- Never contact a real device or the connect service in a check: fakes only (`tools/gallery/pages/FakeConnect.qml`).

## Live test
1. `nix develop -c cargo test -p spectra-contracts -p spectra`, `nix develop -c tools/connect-menu-test/run.sh`.
2. `nix develop -c tools/router-test/load.sh`: the views load, views@1 lists them.
3. Gallery: `ConnectBar`, `ConnectBarMain`, `ConnectPopout`.

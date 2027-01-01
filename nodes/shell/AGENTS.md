# shell node: notes for agents
Read the root AGENTS.md first, then `shell/AGENTS.md`. Tier: experimental.

## Rules
- `needs` lists every contract a shell module or a design piece consumes; a new consumer object in the shell adds its contract here, or the graph check fails.
- It stays `always = true` and has no QML file: the shell's qs registers it on its router connection (`shell/core/Router.qml`).

## Live test
1. `nix develop -c tools/router-test/load.sh`.

# 013 Drop existing code
Status: accepted · Source: you

**Decision:** Old scaffold deleted (`shell.qml`, `Theme.qml`, `qmldir`, `bar/`, `components/`, `overlays/`, `services/`, `docs/superpowers/`). Still in git history if ever needed.
**Kept:** verified API facts → `docs/reference/quickshell-api.md`.

**Flaws:** `flake.nix` still builds the old dev shell (`qs -p ./shell.qml`, Antonio font). Rewrite it when the real project layout exists.

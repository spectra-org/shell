# launcher: notes for agents
Read the root AGENTS.md first; this file adds the rules for launcher. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only (plus anyhow, serde, serde_json, schemars); no other Spectra crate.
- The argv to run always comes from the daemon's config and registry by row id; never run a command the client sends.
- Never run power rows or set wallpapers in checks: tests use a fake `Runner`.
- No row duplicates an app entry (Spectra Music, Calendar, Home are apps, not command rows).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.
- `fzf.js` is vendored and left out of formatting.

## Gotchas
- Logind is probed off the start path: rows are published first without hibernate/firmware, then again when it answers.
- The calculator is our own offline evaluator (`src/calc`); there is no qalc. `100+10%` = 110.
- `launcher.json` that fails to parse is ignored (counts start empty), not an error.
- No Hyprland fade over its motion needs a layer rule `no_anim` on namespace `spectra-launcher` (in the recommended Hyprland set).
- The `>wall` mode is the one wallpaper picker (`designs/minimal/launcher/LauncherWallpaperMode.qml`: chips, Pictures | Sets, the strips; the save sheet in LauncherPanelContent); `spectra:wallpaper` opens it (LauncherWallpapers.qml).

## Live test
1. `nix develop -c cargo test -p spectra-launcher`.
2. `nix develop -c tools/launcher-test/run.sh "" keys` (also `shell`, `e2e`: real daemon on a temp socket, fake Hyprland on socat; needs target/debug/spectra or SPECTRA_BIN).
3. `nix develop -c tools/gallery/render.sh <out> all Launcher,LauncherModes` and look at the PNGs.
Details: docs/running.md (launcher, launcher look, launcher modes).

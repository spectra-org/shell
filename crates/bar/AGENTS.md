# bar: notes for agents
Read the root AGENTS.md first; this file adds the rules for bar. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only (plus anyhow, serde, schemars like every config crate, and rustix for the camera's inotify); no other Spectra crate.
- `Config` mirrors `model::Bar` field for field: `Default`, `base()` and `Override::apply` change together, or a key silently does nothing.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen` and commit the generated files.
- Visuals only in `shell/designs/minimal/`; `shell/modules/bar` is data only. Theme colour roles only, no colour literals.
- Never click real tray items, change the real default audio output or volume, or dispatch to Hyprland in checks. Never call `Privacy.blockMic()` / click the mic glyph or the card's switch against the real PipeWire: it mutes every real input.
- The camera watcher reads only a process's owner, fd links and `comm` (never `cmdline`, `environ` or titles); it runs only while a bar lists `privacy`.

## Gotchas
- Unknown entries in `[bar] entries` and `[[bar.monitors]] entries` are dropped with a warning (094), but validation of everything else is strict and fails the config.
- `tray:<group>` is only a known entry when that `[[bar.tray.groups]]` name exists.
- A `[[bar.monitors]] workspaces = {...}` replaces the whole workspaces table, not single keys.
- Outlined (floating) bars ignore `corners`.
- After editing `tint.frag` run `nix develop -c tools/shaders/build.sh` and commit the `.qsb`.
- The TrayIcons gallery page renders on a private Xvfb with Mesa llvmpipe so shaders show.

## Live test
1. `nix develop -c cargo test -p spectra-bar`.
2. `nix develop -c tools/gallery/render.sh <out> all Bar,Workspaces,WorkspacesActive,TrayIcons,PrivacyChips` and look at the PNGs; window glyphs: `nix develop -c tools/window-symbols-test/run.sh`; tray matching: `nix develop -c tools/tray-match-test/run.sh`; privacy entry: `nix develop -c tools/privacy-test/run.sh`; window glyphs after moves and monitor changes: `tools/displays-test/hyprsplit.sh` (nested Hyprland, its "bar" lines).; which workspaces each monitor's bar shows: `tools/displays-test/bar-monitors.sh <out>` and again with hyprsplit's init.lua.; `only = "active"` per monitor (switch, move, close, the cap): `tools/displays-test/bar-active.sh <out>`, again with hyprsplit's init.lua.
3. Shell load check with a temp `SPECTRA_SOCKET`, `SPECTRA_CONFIG`, `XDG_STATE_HOME`, `SPECTRA_LOCK_PREVIEW=1`, ~6 s; no QML errors.
Details: docs/running.md (bar corners, special workspaces, tray, tray icons, bar audio).

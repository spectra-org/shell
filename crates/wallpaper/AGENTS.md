# wallpaper: notes for agents
Read the root AGENTS.md first; this file adds the rules for wallpaper. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only among Spectra crates, plus `image` (jpeg/png/webp only, for the picker thumbnail cache) and fastrand, serde_json, anyhow, serde, schemars.
- Incremental is off for this crate: its incremental cache broke twice after branch switches (link errors: undefined `precondition_check` / `anon.*.llvm.*` from libspectra_wallpaper). The workspace Cargo.toml sets `incremental = false` in `[profile.dev.package.spectra-wallpaper]`; keep it. If another crate shows the same: `cargo clean -p <crate>`, then the same override.
- Never set real wallpapers in checks; a live daemon writes picks to `<state>/wallpaper.json`, so always use a temp `XDG_STATE_HOME` (and a temp `XDG_CACHE_HOME` if thumbnails run).
- Private folders must never show during a share or be picked by rotation.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- `share_linger_s` (default 0) keeps every monitor safe after a share ends, for apps that stop and restart the stream (Vesktop's preview).
- With `picker_choices = false` (default) the picker's earlier choices stay in `wallpaper.json` but are ignored.
- A config `private` entry naming no folder: a notification at daemon start and a `spectra config check` warning, skipped while `dir` is missing (Nix sandbox).
- The shell draws black while the daemon sends a null path, and no layer at all while it has no entry for a screen.
- The preview in the picker follows only once the selection rests 150 ms.
- The picker is the launcher's wallpaper mode; there is no picker window (the user never used one: 095 round 6). Don't add one back.
- The crate builds with `opt-level = 3` in dev (thumbnail decoding).

## Live test
1. `nix develop -c cargo test -p spectra-wallpaper`.
2. `nix develop -c tools/launcher-test/run.sh "" lag` (picker lag; LAG_DIR=<dir of 4K pictures>, else it generates 200).
3. `nix develop -c tools/gallery/render.sh <out> all LauncherModes,WallpaperSets,RuntimeChoices` and look at the PNGs.
Details: docs/running.md (wallpaper picker, runtime choices).

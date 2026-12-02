# theme: notes for agents
Read the root AGENTS.md first; this file adds the rules for theme. Tier: stable.

## Rules
- Dependencies: `spectra-core` and `spectra-theme-file` among Spectra crates, plus `serde_json`, `serde`, `anyhow`, `material-colors` (std + quantize) and `image` (jpeg/png/webp only, as the wallpaper crate). Never another feature crate.
- The daemon is theme.json's one writer; its shape belongs to [`kit: crates/theme-file`](https://github.com/spectra-org/kit/blob/master/crates/theme-file) (a change there is a contract change for every reader).
- The shipped default `crates/core/schemes/catppuccin-macchiato.json` and the built-in default in [`kit: qml/core/Theme.qml`](https://github.com/spectra-org/kit/blob/master/qml/core/Theme.qml) must stay identical.
- Never derive colours from the sharing wallpaper, and hold wallpaper changes while sharing.
- Credit ported code: caelestia-cli (GPL-3.0) for the smart rules and the Score.
- A config type change: derive `schemars::JsonSchema`, then `tools/nix-options/gen` and commit both.

## Gotchas
- User scheme files are not watched: touching the config (even a comment) picks up a changed one.
- A bad scheme falls back to the default with a reason; it is not a config error.
- `wallpapers = "all"` was tried live and the user did not love it; keep `"main"` the default (122).
- Light mode exists: QML guards with `Theme.dark`; text on non-role colours uses `Look.onColour`.
- The analysis cache key is the picture's path, mtime and size; variant, mode and contrast are not in it (the scheme is made from the cached analysis). An edited picture is analysed again.

## Live test
1. `nix develop -c cargo test -p spectra-theme`.
2. `nix develop -c cargo run -p spectra-theme --example scheme -- <picture|#rrggbb> [variant] [mode] > <tmp>/t.json`, then `GALLERY_THEME=<tmp>/t.json nix develop -c tools/gallery/render.sh <out> filled <Pages>` and look.
3. Compare the multi-wallpaper ways: `nix develop -c cargo run --release -p spectra-theme --example multi_wall -- <a> <b> <c>`.
Details: docs/running.md (look, wallpaper colours).

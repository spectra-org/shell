# spectra-theme

The colour scheme and the look for the daemon: loads and checks a scheme file, or makes one from the wallpaper like Caelestia's dynamic scheme, checks the look config, and writes the resolved result to `theme.json`, which the shell, the apps and spectra-theming all read.

## How it works now
- `[theme] source = "scheme"` (default): `scheme = "catppuccin-macchiato"` or `"catppuccin-latte"` (shipped, embedded by `spectra-core` from `crates/core/schemes/`; Latte is light), or a user scheme `~/.config/spectra/schemes/<name>.json` (a user file wins over a shipped name). All 28 roles as `#rrggbb`, palette roles (red, peach, yellow, ...) optional; a bad one falls back to the default with a log line; `"mode": "light"` makes a scheme file light (else dark). Or an absolute or `~/` path to a base16 YAML (the file Stylix is seeded with; `spectra-theme-file::scheme_yaml`): its 16 colours are theme.json's `base16` block as they are, the roles mapped from them (the inverse of the base16 mapping, with the deepest surfaces and on-colours pushed towards black or white), dark or light by its `variant` (else base00's brightness). Scheme files are not watched.
- `source = "wallpaper"` (`dynamic/`): a seed from a small thumbnail (Celebi quantizer, caelestia-cli's Score), a Material scheme of `variant` (`auto` picks by colourfulness, Caelestia's smart rule), dark or light by `mode` (`auto`: light on a bright wallpaper), mapped onto Spectra's roles with contrast checks (`contrast`); the error roles take the palette's `red` hue at Material's tones, so an error or destructive row is the theme's red. `wallpapers = "main"` (default: only `monitor`'s wallpaper) | `"all"` | `"nudge"` | `"pick"`, `weight` equal/area.
- Follows the wallpaper: 300 ms debounce, held while sharing (never the sharing wallpaper); `transition` cross-fades 200 ms on the new picture's first frame; `follow_preview` recolours live while the picker previews.
- Reactions (127, 136): settings `theme.hold` (wallpaper changes recolour nothing) and `theme.mode` (`"auto"|"dark"|"light"` over `[theme] mode` while a mode holds it, e.g. a morning slot; null: the config's; with `source = "scheme"` the scheme file decides and a held mode is only logged). Applied when the held value changes; under `theme.hold` it waits like any recolour.
- Output: `ThemeChanged`, `LookChanged` (`state.theme`, `state.look`), and `$XDG_STATE_HOME/spectra/theme.json` (shape `spectra-theme-file`, version 1, with a `base16` block for spectra-theming). Analyses cached in `$XDG_CACHE_HOME/spectra/theme-seeds.json`, histograms in `theme-hists/`.
- `[look] style = "filled" | "outlined" | "flat"`, `font = "rubik" | "inter" | "geist"`; the shell's `Look.qml` reads them from theme.json. `density = "comfortable" | "compact" | "auto"` (166 DS2, an experiment) goes only into `state.look`, not theme.json: the shell sets the kit Look's density (`shell/designs/minimal/LookDensity.qml`; auto: compact while every screen is smaller than `compact_below`, default `"1600x1000"` logical px, sent as `state.look.compact_below`), the apps keep their sizes.
- Shell side: [`kit: qml/core/ThemeFile.qml`](https://github.com/spectra-org/kit/blob/master/qml/core/ThemeFile.qml) -> `Theme.qml` (roles) and `designs/minimal/Look.qml`; the music, calendar, home and vault apps read the same file.
- `SPECTRA_THEME_DEBUG=1` (daemon and qs): "theme: ... at <epoch ms>" timing lines.
- History: decisions 019 (roles + swappable themes), 047 (roles, one scheme), 048 (style and font), 098 (scheme from the wallpaper), 116 (base16 in theme.json), 122 (several wallpapers; `"main"` the default again), 131 (a base16 YAML path as the scheme), 136 (`theme.mode` for schedules) (docs/decisions/).

## Files
- `src/lib.rs`: scheme checks, loading, `resolve`; `src/scheme_path.rs`: a base16 YAML path; `src/config.rs`: `[theme]`, `[look]`
- `src/run.rs`: the loop and `theme_file_json`; `src/feature.rs`: the daemon feature
- `src/base16.rs`: the base16 block; `schemes/catppuccin-macchiato.base16.json`
- `src/dynamic/`: `analyse`, `pixels`, `hist`, `score`, `gather`, `combine` (several wallpapers), `roles`, `contrast`, `cache`, `follow`, `run`, `debug`
- `examples/scheme.rs` (a scheme from a picture or colour), `examples/multi_wall.rs` (compare the multi-wallpaper ways)
- `crates/core/schemes/catppuccin-macchiato.json` (the default, in core); [`kit: qml/core/Theme.qml`](https://github.com/spectra-org/kit/blob/master/qml/core/Theme.qml), [`kit: qml/core/ThemeFile.qml`](https://github.com/spectra-org/kit/blob/master/qml/core/ThemeFile.qml), [`kit: qml/designs/minimal/Look.qml`](https://github.com/spectra-org/kit/blob/master/qml/designs/minimal/Look.qml)

## Licence
GPL-3.0-only. The dynamic scheme ports parts of caelestia-cli (GPL-3.0): `CREDITS.md` at the repo root.

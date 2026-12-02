# Third-party code

Spectra is GPL-3.0-only (`LICENSE`). A few files contain or derive from code under other licences, listed here with their notices. Code ported from Caelestia (GPL-3.0) is listed in `CREDITS.md`; the theming targets' MIT pieces (Stylix, Catppuccin, tinted-theming) in https://github.com/spectra-org/theming/blob/master/THIRD_PARTY.md.

Rust crates and other build inputs come with their own licences through Cargo and Nix and are not vendored here.

## BSD-3-Clause

| Piece | Used in | Licence text |
| --- | --- | --- |
| [fzf-for-js](https://github.com/ajitid/fzf-for-js), Copyright (c) 2021, Ajit (vendored through Caelestia) | `shell/modules/launcher/fzf.js` | in full at the top of the file |

## Not third-party

- `shell/modules/windows/keymap.js` (the kit's): Spectra's own code (excluded from formatting only).
- Fonts are not vendored (the kit's `qml/nix/fonts.nix` provides them); icons in the tree are Spectra's own; the mockups load Material Symbols from Google Fonts at view time.
- Weather data: Open-Meteo (CC BY 4.0), credited in the UI.

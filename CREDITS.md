# Credits

## Caelestia

[Caelestia](https://github.com/caelestia-dots) (the shell and caelestia-cli), (c) the Caelestia contributors, GPL-3.0, is Spectra's reference for look, layout, spacing and motion. Spectra is GPL-3.0 too; the files below contain code ported or adapted from it, each credited in its header.

Ported (code taken over and changed):
- `shell/designs/minimal/AreaPicker.qml` (modules/areapicker/Picker.qml, AreaPicker.qml)
- `shell/designs/minimal/BarWorkspaces.qml` (the workspace layout and the active pill's slide)
- `shell/modules/bar/AppSymbols.qml` (the category table of utils/Icons.qml)
- `shell/modules/launcher/fzf.js` (vendored from Caelestia, originally fzf-for-js, BSD-3-Clause: `THIRD_PARTY.md`)
- `crates/theme/src/dynamic/score.rs` (caelestia-cli utils/material/score.py)
- `crates/theme/src/dynamic/mod.rs` (caelestia-cli's smart scheme rules)

Adapted (after Caelestia's behaviour or structure):
- `shell/designs/minimal/BarPopoutState.qml` (Bar.checkPopout hover logic)
- `shell/designs/minimal/BarTrayMenu.qml` and `shell/designs/minimal/traymenu/` (the tray menu)
- `shell/designs/minimal/LauncherPanelContent.qml` and `shell/designs/minimal/launcher/LauncherList.qml`, `LauncherEmpty.qml` (the launcher)
- `shell/designs/minimal/OsdHoverStrip.qml` (the OSD hover spot)
- `shell/designs/minimal/wallpaper/WallpaperStrip.qml` (the wallpaper picker strip)

The kit's adapted files: https://github.com/spectra-org/kit/blob/master/CREDITS.md.

## Others

MIT and BSD pieces (Stylix, Catppuccin, tinted-theming, fzf-for-js) are listed with their licences in `THIRD_PARTY.md`.

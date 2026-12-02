# spectra-share-picker

Spectra's own screen-share picker (123): the `screencopy:custom_picker_binary` that xdg-desktop-portal-hyprland runs. Not a daemon feature: xdph starts it per share, and it always ends with one answer.

- `main`: runs `shell/share-picker.qml` as its own Quickshell process (`launch`, `session`), checks its choice against xdph's lists (`xdph`, ids only) and prints one `[SELECTION]` line, or nothing (cancel)
- `config`: `[sharing.picker]` in config.toml (the daemon only validates it)
- `fallback`: xdph's own hyprland-share-picker when the picker never came up; `focus`: the monitor it opens on

Window titles reach only the picker's Quickshell process (009). Packaged with `spectra` (`bin/spectra-share-picker`); home-manager sets it in xdph.conf (`nix/modules/home/share-picker.nix`).

On `spectra-qsapp` (kit) only.

## How it works now
- xdph starts it per share (`screencopy:custom_picker_binary` in xdph.conf; home-manager `programs.spectra.sharePicker.enable` writes that, off by default since the file may be yours) with its lists in the environment (`XDPH_OUTPUT_SHARING_LIST`, `XDPH_WINDOW_SHARING_LIST`, `XDPH_WORKSPACE_SHARING_LIST_V3`, `--allow-token`), and reads one `[SELECTION]` line from stdout (nothing = cancel). xdph waits with no limit and handles nothing else meanwhile, so this binary always ends.
- It starts `qs -p <shell>/share-picker.qml` (through `spectra-qsapp`) on a private socket (`SPECTRA_SHARE_PICKER_SOCKET`) with its settings as JSON in `SPECTRA_SHARE_PICKER`, waits for `ready`, then for the choice or `cancel`, and checks the choice against xdph's lists by id before answering.
- It opens on the monitor Hyprland says is focused (asked once over Hyprland's socket, `focus.rs`), else `[monitors] main` from the config file.
- `[sharing.picker]` (read here from `SPECTRA_CONFIG` or `~/.config/spectra/config.toml`; the daemon only validates it): `timeout` (10-3600, default 120 s), `refresh` (thumbnails again every N s, 0-60, default 0 = once), `restore` (`xdph` default, `on`, `off`), `fallback` (`hyprland` default, `cancel`), `section` (`screens` default, `windows`, `workspaces`, `region`). A missing or broken config: the defaults, a note on stderr; the picker must open anyway.
- A picker that never comes up: xdph's own hyprland-share-picker (`SPECTRA_SHARE_PICKER_FALLBACK`, else on PATH) runs under the same limit, or it cancels.
- Thumbnails are one still frame at open, taken only after the daemon took `own_capture` (or with no daemon), so they never count as a share.
- Log: `$XDG_STATE_HOME/spectra/share-picker.log` (kinds and ids, never titles).
- Workspaces (138, SPM2): a column per monitor, left to right by x (y ignored), as wide as the monitor's logical width (at least 160 px; when even that doesn't fit the 760 px sheet, the row scrolls sideways: Shift + wheel, a swipe, or the arrows bring the chosen column into view), workspaces stacked with thumbnails in the monitor's shape (portrait too); a column taller than 400 px scrolls by itself. Special workspaces, and any on a monitor xdph didn't list, sit in a row below ("Special", or "Other"). A workspace's monitor: Hyprland's, else its windows', else xdph's only output. Arrows: up and down in a column (down from the last goes below), left and right between columns at the same row. It starts on the workspace shown on the focused monitor.
- Windows (138 addendum): the same columns, today's window cards stacked; a window's monitor is its workspace's, else the window's own in Hyprland, else unknown ("Other", with windows on special workspaces in "Special"). It starts on the focused monitor's shown workspace; the filter keeps the columns ("No match here").
- Shell: `shell/share-picker.qml` (entry), `shell/modules/sharepicker/` (data: `xdph.js`, `picker.js`, `columns.js`, `Picker`, `PickerLink`, `ClaimLink`), `shell/designs/minimal/sharepicker/` and `SharePickerMain.qml` (the SP1 sheet, the SR1 region overlay).
- History: decision 123 (docs/decisions/).

## Files
- `src/lib.rs`: `main`, the settings JSON; `src/main.rs`: the binary
- `src/xdph/`: xdph's lists and the `[SELECTION]` line (ids only)
- `src/session.rs`: one pick, start to end; `src/launch.rs`: the qs process and the log
- `src/config.rs`: `[sharing.picker]` and `[monitors] main`
- `src/focus.rs`: the focused monitor; `src/fallback.rs`: hyprland-share-picker
- `shell/share-picker.qml`, `shell/modules/sharepicker/` (`columns.js`: the Windows and Workspaces columns), `shell/designs/minimal/sharepicker/` (`SourceColumns`, `SourceColumn`); `tools/share-picker-test/`; gallery pages `SharePicker`, `SharePickerMonitors`, `SharePickerWindows`; `nix/hm/share-picker.nix`

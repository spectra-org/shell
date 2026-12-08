# spectra-bar

The bar module: the daemon side of the bar on every monitor. It validates `[bar]` and resolves one bar per monitor; the shell draws it. Everyone running the shell uses it (on by default).

## How it works now
- The daemon reads `[bar]` (`Config` mirrors `spectra_core::model::Bar` field for field), validates it, and on every `WindowsChanged`/`RolesChanged` resolves a `BarInfo` (the default bar plus one bar per monitor) and publishes `BarChanged`; the shell reads it as `state.bar`.
- Per-monitor overrides: `[[bar.monitors]]` with `match` (a role, a port or `desc:`); the first that fits a monitor replaces the fields it sets (`resolve.rs`).
- Defaults: on, position left, corners "all", entries `workspaces, spacer, tray, clock, audio, modes`.
- Entries: `workspaces`, `spacer`, `tray`, `tray:<group>`, `clock`, `audio`, `modes`, `weather`, `home`, `sharing`, `privacy`, `battery`. Unknown entries are left out with one warning per entry, never fatal.
- Privacy entry (049, PC2; not in the default entries): one quiet pill like the workspaces with a glyph for the share (unless a `sharing` entry places it), the microphone and the camera. A dot means an app has it open (peach; the share's red, yellow while something is shown, 130 PB1); a red mic_off means blocked. `[bar.privacy] show = "used"` (default: a glyph while in use, the mic also while blocked) or `"always"` (dim glyphs when idle). Hover the mic or camera for the privacy card (status pills, the apps with their icons, the allow switch for the mic; a share row opens the share card); hover the share glyph for the share card. A left click on the mic flips the block; any other click or a right-click pins the card.
  - Microphone, in the shell (`shell/modules/privacy`): PipeWire input streams with an active link mean "in use" (a stream whose links are paused only holds the device, e.g. an Android emulator) (output captures and pavucontrol's level meters left out). A click mutes every input source; another puts each back as it was. A source unmuted during the block is muted again and the card says so. The block survives a QML reload, not a qs restart.
  - Camera, in the daemon (`src/camera/`): while a bar lists `privacy`, after any open or close of a `/dev/video*` (inotify, at most every 2 s; every 2 s without inotify; 146) the names (`comm`) of your own processes with a `/dev/video*` open, published as `state.camera` (`watching`, `apps`). No window titles (009). An app using the camera through PipeWire shows as `pipewire`.
- Battery entry (166 BB1; not in the default entries): the battery glyph alone, its fill level in seven steps (`shell/modules/power` from `state.power`); charging primary, on AC the `power` glyph, low (`[power] low`, on the battery) peach, critical error on an errorContainer slot; no layout space without a laptop battery. Hover opens its popout, a click pins it: the percent and what it means (time left or to full), a level bar, the power source and draw, why performance is limited, and the power profile as segments (a click switches through the daemon; left out without power-profiles-daemon).
- Sub-tables: `[bar.workspaces]` (incl. `.special` glyphs), `[bar.tray]` (look, groups, menu icons, tint), `[bar.clock]`, `[bar.audio]` (look, clicks, popout), `[bar.privacy]`.
- Everything live (Hyprland workspaces, tray items, PipeWire audio, clock) runs in the shell: `shell/modules/bar` (data), `shell/designs/minimal/Bar*.qml` (visuals).
- Tray icon tint is a GPU shader ([`kit: qml/designs/minimal/blocks/shaders/tint.frag`](https://github.com/spectra-org/kit/blob/master/qml/designs/minimal/blocks/shaders/tint.frag), the `.qsb` is committed). "Move to group" picks (off by default) live in `$XDG_STATE_HOME/spectra/tray-groups.json`, written by the shell.
- A `[[bar.tray.groups]]` takes `items` (explicit, first) and `categories` (freedesktop Categories; the item's desktop file is found by its id or title against file name, StartupWMClass, Exec program, Name; 137). Tests: `tools/tray-match-test/run.sh`.
- History: decisions 036, 049, 050, 052, 055, 062, 064, 065, 119, 137 (docs/decisions/). 119 replaced 062's default tint with "spread".

## Files
- `src/lib.rs`: `Config`, `Override`, validation, unknown-entry drop, the run loop.
- `src/resolve.rs`: per-monitor resolution.
- `src/feature.rs`: `BarFeature` (registers with the daemon).
- `src/camera/`: the camera watcher (`scan.rs` reads `/proc`, `devices.rs` the inotify on `/dev`).
- `shell/modules/power/`: the battery and profile data; `shell/designs/minimal/battery/`: the entry, its colours and the popout.
- `shell/modules/privacy/`: microphone use and block, the camera from `state.camera`; `shell/designs/minimal/privacy/`: the pill, its glyphs and the card.
- `shell/modules/bar/`: workspaces, specials, tray (matching, placement, spread), clock, menu symbols, own window glyphs (`ownWindows.js`).
- `shell/designs/minimal/Bar*.qml`, `TrayIconImage.qml`: the visuals.
- `tools/window-symbols-test/`, `tools/tray-match-test/`, `tools/privacy-test/`: window glyph, tray matching and privacy entry tests; gallery pages Bar, Workspaces, Tray, TrayIcons, TrayMenu, AudioLooks, AudioPopout, PrivacyChips, Battery.

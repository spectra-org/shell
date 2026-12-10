# shell

Spectra's Quickshell shell: everything on screen (bar, desktop widgets, launcher, notifications, lock screen, OSD, wallpaper, game overlay, share indicator, panels). It reads the daemon's state over the socket and draws it with a design; the apps (music, calendar, home, vault) plug in their QML packages by links.

## How it works now
- Entry `shell.qml` loads `designs/<SPECTRA_DESIGN or minimal>/Design.qml` through a `LazyLoader` (so reloads hand over, the session lock above all). App id `spectra`, GTK icon theme (the original `QT_QPA_PLATFORMTHEME` goes back to launched apps via `core/SessionEnv`). Windows that draw nothing at idle (bar popout, history drawer, OSD, stats panel, docks on screens nothing docks on) are unmapped until shown (148: a mapped window costs a render thread and a GPU context); their slides need the `no_anim` layer rules. `tools/window-map-test/` checks it. Other entries: `share-picker.qml` (the share picker's own process), `music-app.qml` (a forwarder to [`music: /`](https://github.com/spectra-org/music)).
- `core/`: data only. `Daemon.qml` is the socket client (`SPECTRA_SOCKET`, else `$XDG_RUNTIME_DIR/spectra.sock`): it handles `hello`, `state` and `error`; every other message goes out as `Daemon.message(msg)`, and `Daemon.reset()` fires when the daemon goes away. Until the daemon answers (and while it is gone) `state` is the cached look from `StateCache.qml` (`$XDG_STATE_HOME/spectra/state-cache.json`), so the first frame has wallpaper and bar.
- `core/ThemeFile.qml` (with `Theme`, `SessionEnv`, `Paths`, `ServiceLink` linked in from the QML kit [`kit: qml`](https://github.com/spectra-org/kit/blob/master/qml)) reads `$XDG_STATE_HOME/spectra/theme.json` (watched; the daemon writes it) and feeds `Theme.qml` (colour roles, light/dark, cross-fade) and the design's `Look.qml`; every app with this kit repaints together. `AppIcons.qml`: Spectra's apps' icons in the theme's colours.
- `core/AppAccounts.qml`: which hosted apps (music, calendar, home) have no account and whether one is declared in the config (`managedByConfig`), bound in by the design from each app's own link (`designs/minimal/apps/AppAccountsFacts.qml`), and `[apps.<app>] no_account` from `state.apps`: `hide` (default) takes the app's widget and bar entry away, `connect` shows a quiet Connect card or bar pill (`designs/minimal/apps/`). `addMusicAccount()`, `addCalendarAccount()`, `addHomeAccount()` open the app's Add account (the design does it). The welcome (173) uses the same.
- `modules/<feature>/`: data only, one per feature (bar, media, lock, launcher, notifications, osd, sharing, stats, wallpaper, weather, ...). A module takes its own replies from `Daemon.message` (by `msg.type`) and drops them on `Daemon.reset()`. Modules may use `Quickshell.Hyprland` directly; a module never imports another module (shared ones aside).
- `designs/minimal/`: all visuals of the one built design (047-057). `Look.qml` is the strict size, spacing and type scale and the style (filled, outlined, flat) and font; `blocks/` the shared pieces (Button, Card, Chip, Field, Surface, `StyledFlickable`, `StyledListView`, `WheelScroll`...); `motion/` the animations (those three, `accounts/`, `AppWindow`, `SelectionRing` and `CalendarMenu` are linked in from [`kit: qml`](https://github.com/spectra-org/kit/blob/master/qml)). Feature folders (`game/`, `sharing/`, `sharepicker/`, `launcher/`, `media/`, `notifications/`, `wallpaper/`, `weather/`, `accounts/`).
- Links into the apps: `modules/{music,calendar,home,vault}` and `designs/minimal/{music,calendar,home,vault}` point into `apps/*/shell`; the apps link back to the kit (core, Look, blocks, motion...), never copies.
- Fonts: `assets/fonts` (a link the dev shell makes, git-ignored; the package has its copy; `SPECTRA_FONT_DIR` overrides). `assets/pam.d` for the lock screen.
- Quickshell reloads `shell/` by itself on every save; no restart needed.
- History: decisions 021 (core + swappable designs), 047 (theme roles), 048 (minimal design styles), 083 (one theme for every app), 091 (scroll views), 096 (fast start, state cache), 118 (Daemon.message/reset) (docs/decisions/).

## Files
- `shell.qml`, `share-picker.qml`, `music-app.qml`: entries
- `core/`: Daemon, StateCache, ThemeFile, Theme, AppIcons, SessionEnv, AppAccounts
- `modules/`: the data per feature
- `designs/minimal/`: the visuals; `Design.qml` the root, `Look.qml` the scale, `blocks/`, `motion/`
- `assets/`: fonts, pam.d
- `tools/gallery/` (off-screen renders of the real pieces, pages in `tools/gallery/pages/`), `tools/scroll-test/`, `tools/placement-test/`, `tools/share-test/`, `tools/game-test/`, `tools/launcher-test/`, `tools/window-map-test/`; `crates/spectra/tests/scroll_views.rs`, `size_imports.rs`, `architecture.rs`

## Licence
GPL-3.0-only. Several design and module files port or adapt Caelestia (GPL-3.0; `CREDITS.md` at the repo root); `modules/launcher/fzf.js` is fzf-for-js (BSD-3-Clause; `THIRD_PARTY.md`).

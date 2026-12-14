# spectra-media

The media module: the daemon side of the desktop media widget and the media keys. It validates `[media]`, resolves the widget's monitors, mode visibility and the pause flags, and publishes `MediaInfoChanged`. MPRIS itself runs in the shell. The user has the widget docked on the left-of-main monitor.

## How it works now
- The daemon resolves `MediaInfo` from `[media]`, monitors, roles, modes and whether idle has the screens off (`Dpms`, for `pause_on_idle`) and publishes it as `state.media`; no track data passes the daemon.
- The shell (`shell/modules/media/`) follows MPRIS players: `player = "follow"` (default: the one playing, else the last played) or `"prefer"` with `prefer = ["YT Music", ...]`. Spectra's own music player shows here too, with its extras (lyrics line, chapters, shuffle).
- Keys: `spectra:media_toggle|next|prev|stop` (Hyprland globals, handled in the shell). No media panel; the widget is the media card.
- Widget `[media.widget]`: `enable`, `monitor` (role or spec, default main), `position`, `size` (160-1200), `show_idle`, `place = "float"|"dock"`, `dock = "panel"|"card"`, `follow = "covered"|"busy"|"off"` and `follow_monitors` (moves to where it is seen), `look = "app"` (default)|`cover`|`lyrics`, `switcher = "bubbles"` (default)|`header`|`tabs`|`chips`|`dots`|`below`|`pill`, `lyrics`, `shuffle` (off), `spoken_bar`.
- `single_monitor = "show"` (default) | `"hide"` (166): hidden while only one monitor is connected (a laptop alone), back with a second; the daemon leaves its `monitors` empty (`SingleMonitor` in spectra-core).
- The widget keeps one height; its controls end in a volume slider for the player's own PipeWire streams (matched by name in `streams.js`).
- Browser times: `PlayerClock` keeps length and a position anchor per track and re-reads Position/Metadata with dbus-send while playing (Quickshell loses them).
- `pause_on_lock`, `pause_on_idle` (both off): pause, and on unlock/wake resume only what Spectra paused. `[media.modes] gaming|sharing|locked = "normal"|"hidden"`.
- The widget's monitor can also be picked at runtime ("Show on", only with `[monitors] widget_menu = true`), remembered in `<state>/monitors.json` by crates/monitors.
- History: decisions 042, 056, 063, 068, 073, 097 (docs/decisions/). 042's media panel was removed; 097 replaced the widget looks and made `app` and `bubbles` the defaults.

## Files
- `src/lib.rs`: `Config`, `WidgetConfig`, looks, switchers, the run loop; `src/resolve.rs`: widget monitors and mode views; `src/feature.rs`: `MediaFeature`.
- `shell/modules/media/`: Media.qml (the singleton), MediaPause.qml (the pause rule), MediaRule.qml, MediaShortcuts.qml, PlayerWatch.qml, PlayerClock.qml, PlayerFocus.qml, clock.js, streams.js (data).
- `shell/designs/minimal/media/`, `Media*.qml`, `MediaWidget.qml`: visuals.
- `tools/media-clock-test/` (also `focus.sh`), `tools/stream-test/`, `tools/placement-test/`; gallery pages MediaSwitch, MediaWidget, MediaSkeleton, MediaLooks, MediaSwitchers, MediaCard, DockWidgets.

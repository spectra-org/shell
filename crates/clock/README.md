# spectra-clock

The big clock (163): the lock's large clock and date as a desktop widget on a monitor with nothing else on it. The daemon validates `[clock]`, resolves the widget's monitors and mode visibility and publishes `state.clock`; the shell draws, drifts and moves it. Off by default.

## How it works now
- `[clock.widget] enable = true` shows it on `monitor` (a role such as `right-of-main`, a spec or a port; one that matches nothing: the main monitor), centred on the Bottom layer: above the wallpaper, under windows.
- The face is the split lock's clock and date (`LockEntry` `clock` and `date`, large: `clockLarge` 176 Light, the date in capitals): the same pieces, so a change to the lock's look changes both.
- Drift (`drift = true`, default): it moves along a figure-eight around the centre, one loop every two hours, at most 10 % of the screen each way; once a minute a 600 ms glide of a few px. `drift = false` keeps it centred.
- Follow (120, the desktop widgets' mechanism): `follow = "busy"` (default) moves it to the centre of the first free monitor (`follow_monitors`, or every monitor left to right) while any window is on its monitor's workspace, and back when that is empty; `"covered"` only when a window overlaps it; `"off"` keeps it home.
- `single_monitor = "show"` (default) | `"hide"` (166): hidden while only one monitor is connected (a laptop alone), back with a second; the daemon leaves its `monitors` empty (`SingleMonitor` in spectra-core).
- Modes: `[clock.modes] gaming|sharing|locked|<yours> = "normal"|"hidden"`; `locked` is hidden unless set `"normal"`. Sharing shows it: the time is not private.
- History: decision 163 (docs/decisions/).

## Files
- `src/lib.rs`: `Config`, validation, the modes that hide it, the run loop; `src/resolve.rs`: `ClockInfo`; `src/feature.rs`: `ClockFeature`.
- `shell/modules/clock/BigClock.qml`: the state (data only); `drift.js`: the drift path.
- `shell/designs/minimal/BigClockWidget.qml` (the window, a DesktopWidget) and `BigClockFace.qml` (the face in its drift room).
- Gallery page SceneBigClock; probes `tools/drift-test`, `tools/placement-test` (its clock cases).

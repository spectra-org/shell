# spectra-osd

The OSD module: the daemon side of the on-screen display for volume, mic and brightness. It validates `[osd]`, resolves the target monitors and mode visibility, and publishes `OsdInfoChanged`; the shell shows the OSD. On by default.

## How it works now
- The daemon resolves `OsdInfo` from `[osd]`, the monitors, roles and active modes (on `WindowsChanged`, `RolesChanged`, `ModesChanged`) and publishes it as `state.osd`.
- The shell (`shell/modules/osd/Osd.qml`) reads `level@1` only (198): it pops up when a provider says `show` for a level in its slot and hides after `hide_delay_ms` (2000, 200-30000) unless the pointer is on it. Providers: the audio node (volume, mic) and the brightness node (monitors, keyboard); a user's node fits the same way.
- The slot: `[designs.minimal.layout] osd` (any level ids), else `[osd] entries`.
- Entries: `volume`, `mic`, `brightness`, `keyboard` (default `volume, brightness, keyboard`; `keyboard` shows only with a keyboard backlight: its levels as ring segments up to 10, else a plain ring, labelled "Keyboard · 2 of 3", 166 KB).
- Brightness (166 BO1): the ring shows the screen that changed last (`[brightness] keys` may change one that is not focused); with more than one screen with a brightness it is named beside the ring ("Built-in" for a laptop panel, else the monitor's EDID model), alone it is the plain ring. Any screen's change shows the OSD where `monitor` says.
- `monitor = "focused"` (default) | `"all"` | a role or monitor spec; a spec that matches nothing falls back to the focused monitor.
- `[osd.modes] gaming|sharing|locked = "normal"|"hidden"`.
- Look: `look = "drawer"` (default, out of the right edge like the launcher) | `discs` | `card` | `bare` | `sliders`; `orientation = "auto"|"vertical"|"horizontal"` (auto = a column on the right edge).
- `hover = true`: a 1 px strip on every monitor's free right edge shows it there (not on edges shared with another monitor, not over fullscreen windows; layer namespace `spectra-osd-hover`).
- Wheel over a ring changes it, a click on volume or mic mutes; sliders drag. The wheel, drags and clicks are `level@1` commands. The volume keys are the audio node's (`nodes/audio/VolumeKeys.qml`), the brightness and keyboard keys `shell/modules/brightness/LightKeys.qml` (`brightness@1` commands).
- History: decisions 041, 048, 054 (docs/decisions/). 054 replaced 041's oval pill with rings and the drawer.

## Files
- `src/lib.rs`: `Config`, validation, the run loop; `src/resolve.rs`: target monitors and mode visibility; `src/feature.rs`: `OsdFeature`.
- `shell/modules/osd/`: `Osd.qml` (state: shown, hover, the slot), `levels.js` (which level an entry shows), `Screens.qml` (names, fullscreen, shared edges).
- `shell/designs/minimal/Osd*.qml`: the panel, its content, the hover strip; `osd/`: one level (`OsdEntry`) as a ring or slider.
- Gallery pages Osd, OsdDrawer, OsdLaptop.

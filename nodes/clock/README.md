# clock node

The bar's clock as a node with a view (198): `process = "none"` (nothing to run) and one view, `clock` (`ClockBar.qml`, fits `bar`). It takes exactly the path a user's node takes: node.toml `[[views]]`, `views@1` lists it, the bar's `ViewSlot` loads it for the entry `clock`.

## How it works now
- **The view (`ClockBar.qml`):** a design@1 `Label` with the bar's clock tokens (`Look.barClockRole`, `barClockLineHeight`), the format from the bar's `[bar.clock]` (`cfg.format`, per monitor too), and the time from `Spectra.now` (the shell's api, 184): the wall clock read every second (`shell/core/WallClock.qml`), to the minute unless a bar format shows seconds. The gallery's fixed time comes the same way.
- Builds against `Spectra.Design` only (no extras), so it fits any design that implements design@1.

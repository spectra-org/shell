# weather node

Provides the bar's `weather` item on `indicator@1` (docs/contracts/indicator.md): the current condition's glyph over the rounded temperature, suggested look `value`, dimmed (`tone = "off"`) while the data is stale, gone while the weather is off, hidden by a mode (`[weather] modes`) or without data. Rust, linked into the daemon: `crates/weather/src/node/`, beside the weather module that fetches it ([`crates/weather`](../../crates/weather/README.md)); it follows the module's `WeatherInfo` on the bus. The design draws the item (minimal: `BarIndicator`'s `value` look, a pill). Consumer: the bar's `weather` entry.

## How it works now
- No commands: the item has no actions and no popout; every `act` is refused.
- The gallery pins the `weather` fake of indicator@1; a test keeps it equal to what the node says for the gallery's weather.

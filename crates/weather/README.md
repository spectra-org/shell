# spectra-weather

The weather module: finds the location, fetches and caches the report from Open-Meteo and publishes it in the configured units. The shell shows it as a desktop widget, a lock screen entry and a bar entry. On by default; the user has the widget docked on the left-of-main monitor. The first crate with network access.

## How it works now
- Location: `[weather] location = "Vienna"` (geocoded once) or `"lat,lon"`; unset: an IP lookup via ip-api.com (plain http; `ip_lookup = false` turns it off). `name` overrides the shown place name.
- Ports and adapters: `WeatherProvider` and `IpLocator` (`provider.rs`), adapters `open_meteo` and `ip_api` (`adapters/`, the only place that names a provider), HTTP injected as `Http` (`http.rs`: blocking ureq on the blocking pool, 15 s timeout, no redirects, errors never contain the URL).
- `run.rs`: fetches every `refresh_min` (30, 15-360) on a 60 s tick; failures retry with backoff (30 s, doubling, at most 300 s); a failed location lookup keeps retrying until one works in this run.
- Cache: the report (always metric) in `<state>/weather.json`; on start a cache for the same location source is shown first (a changed location starts empty). `units = "metric"|"imperial"` converts for display only, no refetch.
- Publishes `WeatherInfoChanged` (settings, widget monitors, mode views; `state.weather`) and `WeatherForecastChanged` (the report).
- Widget `[weather.widget]`: `enable`, `monitor`, `position`, `size`, `place = "float"|"dock"`, `dock`, `follow`, `follow_monitors`, `look = "tiles"` (default)|`hero`|`minimal`, `hours = "curve"` (default)|`columns`|`toggle`.
- `single_monitor = "show"` (default) | `"hide"` (166): hidden while only one monitor is connected (a laptop alone), back with a second; the daemon leaves its `monitors` empty (`SingleMonitor` in spectra-core).
- Entries: `weather` in `[lock] entries` and `[bar] entries`. `[weather.modes] gaming|sharing|locked = "normal"|"hidden"`. No panel: a click on the widget or bar entry does nothing.
- History: decisions 043, 056, 063, 068, 097 (docs/decisions/). 043's weather panel was removed; 097 replaced the widget looks (default `tiles`).

## Files
- `src/config.rs`: `[weather]`, `[weather.widget]`, units, looks; `src/resolve.rs`: widget monitors and mode views.
- `src/provider.rs`: the ports; `src/adapters/`: Open-Meteo, ip-api, the kinds; `src/http.rs`: the HTTP port and `system_http()`.
- `src/run.rs`: the loop, backoff; `src/cache.rs`: weather.json; `src/model.rs`, `src/view.rs`: the report and its shown units.
- `src/feature.rs`: `WeatherFeature`; `src/tests.rs`.
- `shell/modules/weather/Weather.qml`: data; `shell/designs/minimal/weather/`, `Weather*.qml`, `LockWeather*.qml`: visuals. The bar's weather entry is the `weather` node's indicator@1 item (`src/node/`, nodes/weather), drawn by the design.
- Gallery pages WeatherLooks, WeatherHours, WeatherWidget, DockWidgets.

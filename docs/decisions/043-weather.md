# 043 Weather
Status: done · Source: you + inferred · panel removed 2026-11-23 (you)

**Decision:** Current weather and forecast from Open-Meteo, shown wherever you place it (you): a desktop widget, a lockscreen entry and a compact bar entry, each configurable on its own.

**Where (you: "wherever I want it to be"):**
- **Desktop widget:** the full version. `[weather.widget] enable`, `monitor`, `position`, `size`, the same keys as the media widget (042). Default (inferred): on, on `main`, `top-right`, so it doesn't sit on the media widget's corner.
- **Lockscreen:** `weather` in `[lock] entries`: icon, temperature, today's high and low. Opt-in.
- **Bar (you: "more minimal"):** `weather` in `[bar] entries`: icon and temperature. Opt-in. No click (since the panel was removed).
- ~~**Panel (inferred):** `spectra:weather` on the focused monitor, like the media panel: current, hourly, 7 days, sunrise and sunset.~~ **Removed (you, 2026-11-23):** "for weather, just remove the detail view that opens when I click the weather widget; it's ugly and I don't like the idea of it." Gone: the panel, the click on the widget (floating and docked) and the bar entry, the `spectra:weather` shortcut, the launcher row "Weather". Your explicit "drop" overrides the keep-every-option rule; nothing is left as a config option. A click on the widget or the bar entry does nothing.

**Location (you: "like Caelestia"):**
- `location = "Vienna"` (looked up once with Open-Meteo's geocoder) or `"48.2,16.4"`. `name` optionally sets the shown name for coordinates.
- Without one, an IP lookup, by default the one Caelestia uses (`ip-api.com`), at daemon start and every 6 h (inferred). `ip_lookup = false` turns it off, and weather then stays empty until a location is set.

**Units (you):** `units = "metric"` (default) | `"imperial"`. Times are 24-hour.

**Context (you):** `[weather.modes] sharing = "hidden"`… per mode: `"normal"` | `"hidden"`, default normal. Hides the widget and the bar entry. The panel is opened by hand, and the lockscreen entry has its own opt-in.

**How (inferred):**
- A daemon module `crates/weather` (023): it fetches, caches and publishes. It is the project's first Rust HTTP client, so the plan picks one (rustls, nothing installed on the system).
- `refresh_min = 30` (15-360). After suspend it refreshes as soon as the data is older than that.
- The last result is kept in the state dir, so a lock at start shows weather before the network is up. A failed fetch keeps the last data and marks it stale.
- `state.weather` holds the current conditions and config. The forecast travels in its own `weather` message, as `wallpapers` does (037), because `state` is resent in full on every change.
- A plain `condition` value (`clear`, `cloudy`, `fog`, `rain`, `snow`, `storm`) replaces the provider's weather codes, so a design can react later without knowing them.

**Swappable providers (you):**
- `crates/weather` has its own model (location, current, forecast, condition) and two interfaces: one finds the location from the IP, one fetches the weather. ip-api and Open-Meteo are adapters behind them, each in its own file, and tests use fakes.
- Only an adapter knows a provider's URL, JSON and codes. Nothing of it reaches the rest of the module, the protocol, the shell or the designs.
- So a new provider is one new adapter file plus its name in config: `ip_lookup = "ip-api"` (default) | `false`, `provider = "open-meteo"`. The cached file stores our model, so a swap doesn't invalidate it.
- The geocoder for `location = "Vienna"` belongs to the weather provider's adapter, so it swaps with it.

**Rulings (plan, 2026-11-03):**
- The credit comes from the adapter (`WeatherProvider::credit()`) and travels in `state.weather.credit`. A design hard-coding "Open-Meteo" would break the swap rule.
- The model stores metric. The daemon converts when publishing, so changing `units` needs no refetch and the cache stays unit-free.
- A configured location never falls back to the IP lookup, not even when a city isn't found. A configured location means you don't want that lookup.
- Stale means the last fetch attempt failed while older data is shown. Failed fetches retry after 30, 60, 120, 240, then 300 s.
- The refresh check compares wall-clock time once a minute, so it catches up after suspend.
- The cache is keyed by the location setting (`coords:...`, `city:...`, `ip`). A different setting ignores the cached file; a different provider doesn't.
- The lock and bar entries never show the city; the widget and panel do.
- Exact coordinates, IPs and city names are never logged.
- Geocoding takes the first result (the provider orders them by relevance).

**Rulings (build):**
- Failed IP lookups retry on the same schedule until one works, also with a cached location.
- A moved IP location isn't shown until a fetch for it works.
- `enable = false` ignores the cache and publishes no credit.
- A report or location dated in the future counts as due.
- The no-data panel hides the credit.
- `WeatherFormat` and `WeatherHours` are design helpers shared by the widget and panel.
- Redirects are refused: any non-2xx reply is a failed request, so a tampered plain-http reply can't send the daemon elsewhere.
- A place name from a provider is capped at 128 characters.
- Stale data dims the temperature on the bar and lock entries, with no added text.

**Flaws:**
- **The IP lookup runs by default and is plain http.** ip-api's free tier has no SSL. At every lookup, ip-api learns your IP, and anyone on your network can see the reply (your rough location) or change it, which would only change the weather and the city you see. ip-api says it keeps the IP in memory for up to a minute and logs no requests. Setting `location` avoids all of it. **I'd set `location` for your setup.** It's also your choice to keep this as the default: a fresh install contacts ip-api without asking.
- **A VPN gives the VPN's location,** and an IP lookup can be off by a whole city even without one.
- **Open-Meteo sees your coordinates and IP** on every fetch, whichever way the location was found. Its free API allows under 10,000 calls a day, is non-commercial only, and its data is CC BY 4.0, so the panel should credit it. A commercial fork would need a paid plan, and so would ip-api.
- **The widget and bar show your city and local weather in a screen share** unless you set `[weather.modes] sharing = "hidden"`. The default is `"normal"`.
- **The lockscreen shows the weather** to anyone at your desk, if you add the entry. The lock entry doesn't show your city, but the widget and panel do.
- **The daemon gains network access** for the first time, and a new dependency tree with it.
- **The widget sits under windows,** like the media widget, and two widgets configured to the same corner overlap. Nothing checks for that.
- **The default weather widget means a network request without any config.** The alternative is `enable = false` until you opt in. I kept it on because you asked for Caelestia's behaviour.
- **A swap still means a code change and a rebuild** the first time: config only chooses among adapters that exist, and only one of each ships now. A provider that lacks a forecast part (no hourly forecast, no sunrise) leaves it empty, so the views must cope with gaps. It must still supply all of `Current`'s fields; an answer without them is a failed fetch.
- **Geocoding takes the first result,** so a place name can pick the wrong town. Coordinates are the way out.
- **`weather.json` holds your location** with default umask permissions, like the other state files, and a failed write can leave a temp file. A typo in the config may quote that line, including `location`, in the startup error.
- **Hours and "today" are as of the last fetch.** With a long `refresh_min` the next-hours row can show past hours, and sunrise, sunset and high/low can be yesterday's just after midnight, without a stale mark. Hourly icons always use the day variant.
- **Daemon stop or logout can take up to 15 s longer** while a request is running.
- **After a suspend during a retry wait,** the next attempt can take up to 5 min.
- **Without the panel (2026-11-23) the forecast is only in the widget:** when windows cover it and `follow` finds no free monitor, there is no other way to see it. The 7-day list and the panel's day sunrise/sunset view are gone; the widget's looks show what they show.

**Open:**
- none. You accepted weather as is (2026-11-03); look changes can come later.

**Later (you: "first none, but cool idea"):**
- Designs reacting to the weather, like a rain animation while it rains outside. `condition` is there for it.
- Weather alerts (rain soon, storms, heat).
- Weather and calendar together (you, 2026-11-23: "the data is fun and at some point we could try integrating weather and calendar together"), e.g. the forecast beside the days in the calendar. Not decided.

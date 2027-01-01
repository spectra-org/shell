# weather: notes for agents
Read the root AGENTS.md first; this file adds the rules for weather. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` (and `spectra-contracts`, `spectra-router` for its node, `src/node/`) plus `serde`, `serde_json`, `anyhow`, `ureq`, `percent-encoding` (and schemars); no other Spectra crate.
- Never contact ip-api.com or Open-Meteo in checks or tests: tests pass a fake `Http`; live checks set `[weather] enable = false`.
- Providers stay behind the `WeatherProvider` / `IpLocator` ports; only `adapters/mod.rs` names a provider.
- HTTP errors never carry the URL (it holds the location); redirects are refused so a tampered plain-http reply can't send us elsewhere.
- The cache stays metric; units are a view, never a refetch.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- Without `location`, the IP lookup runs over plain http (ip-api's free tier); `ip_lookup = false` turns it off.
- `refresh_min` is 15-360; the loop ticks every 60 s, retries back off 30 s doubling to 300 s.
- The cache is used only when its key matches the location source; changing `location` starts empty.
- A check daemon with weather on would hit the network at start: always disable it in check configs.
- `position = "center"` cannot dock (config error); docked widgets never follow.

## Live test
1. `nix develop -c cargo test -p spectra-weather` (fake HTTP only).
2. Live daemon checks on a temp socket/config/state with `[weather] enable = false`.
3. `nix develop -c tools/gallery/render.sh <out> all WeatherLooks,WeatherHours,DockWidgets` and look at the PNGs.
Details: docs/running.md (weather, docked widgets, widgets follow).

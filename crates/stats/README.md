# spectra-stats

System stats for the game overlay: CPU, GPU and RAM load every 2 s, GPU details (temperature, clock, power, VRAM) and the game's frame rate from MangoHud's log. Used by the overlay panel and strip in the shell while game mode or a game session is on.

## How it works now
- Samples only while game mode is on (2 s timer, 5 s in battery mode: `state.power.battery_mode`, `pace.rs`); while a session is away the timer stops and the last value stays with `shown: false`; `stats: null` once neither is left. Publishes `StatsChanged` (`state.stats`).
- Reads `/proc/stat`, `/proc/meminfo` and DRM sysfs. GPU: the card with the most VRAM unless `[stats] gpu = "cardN"`; details from its hwmon and amdgpu's VRAM files (missing on NVIDIA: those values are none).
- History: the last 60 samples per value (two minutes) are kept in the daemon, so they outlive the panel hiding, a shell reload and the game leaving the screen.
- FPS (`fps/`): MangoHud's CSV log in `$XDG_STATE_HOME/spectra/mangohud`, read every 250 ms, published once a second. In battery mode read and published once a second. The log the game's pid holds open (`/proc/<pid>/fd`), else the newest live one. Old logs are deleted after 10 min. No log: no FPS (the shell leaves the card out).
- The panel never shows on the main monitor or the game's (`place.rs`). `[stats] monitor` is a selector (role, `desc:`/`make:`/`model:`/`serial:` or connector) and wins among the rest; then the `comms` monitor, then the next monitor right of the game's, else left; none left: no panel.
- MangoHud setup (`spectra-mangohud`, `programs.spectra.gaming.*`) lives in `tools/mangohud/` and `nix/`; this crate only reads the log.
- Shell: `shell/modules/stats/` (Stats, History, GameAudio), `shell/designs/minimal/game/` and `StatsPanel.qml`.
- History: decisions 028 (GPU with most VRAM), 060 (panel slides in), 092 (sessions, FPS, new panel; replaced the old S2 stats panel) (docs/decisions/).

## Files
- `src/lib.rs`: config, sampling loop, publishing; `src/feature.rs`: the daemon feature
- `src/read.rs`: `/proc` and sysfs readers; `src/gpu.rs`: GPU details; `src/history.rs`: the sample history
- `src/fps/`: `csv` (MangoHud lines), `pick` (which log is the game's), `tail` (following it)
- `src/place.rs`: the panel's monitor
- `shell/modules/stats/`, `shell/designs/minimal/game/`, `shell/designs/minimal/StatsPanel.qml`; `tools/game-test/`, `tools/mangohud/`; gallery pages `Stats`, `GameStrip`

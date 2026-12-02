# stats: notes for agents
Read the root AGENTS.md first; this file adds the rules for stats. Tier: stable.

## Rules
- A feature crate: depends on `spectra-core` only among Spectra crates; never on another feature crate.
- `/proc/<pid>/fd` is read only to find the MangoHud log (links compared with the log folder); keep nothing else of the process.
- Never touch the user's Steam or launch options; give them the line (see docs/running.md, game overlay).
- A config type change: derive `schemars::JsonSchema`, then `tools/nix-options/gen` and commit both.

## Gotchas
- The timer runs only in game mode; an away session keeps the last value with `shown: false`. "No timer" is the normal idle state.
- MangoHud's log folder must be under home (`$XDG_STATE_HOME/spectra/mangohud`): Steam's container shares home, so Proton games reach it.
- MangoHud 0.8.4 never starts the autostart log with `no_display`; Spectra's MangoHud.conf draws nothing with `alpha=0` instead.
- A bad `[stats] gpu` warns once per lifetime and falls back to the auto pick.
- `[stats] monitor` is a selector (like the widgets'). The panel never lands on the main monitor or the game's: the selector is ignored when it names either; else the `comms` monitor, then the next monitor right of the game's, then left (none left: no panel). Roles come from `RolesChanged`.
- NVIDIA has no hwmon/VRAM files in sysfs: GPU details stay none.

## Live test
1. `nix develop -c cargo test -p spectra-stats`.
2. `nix develop -c tools/gallery/render.sh <out> all Stats,GameStrip` (`GALLERY_SCALE=2` only for these pages; delete `<out>` after).
3. Real FPS: vkcube on a private Xvfb (`-nolisten unix`) with lavapipe under spectra-mangohud and a temp XDG_STATE_HOME, then `spectra game status` against a temp-socket daemon prints the FPS source.
Details: docs/running.md (game overlay).

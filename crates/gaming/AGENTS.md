# gaming: notes for agents
Read the root AGENTS.md first; this file adds the rules for gaming. Tier: stable.

## Rules
- A feature crate: depends on `spectra-core` only among Spectra crates; never on another feature crate.
- Privacy: from `/proc/<pid>/environ` read only the two Steam keys (`SteamAppId`, `SteamGameId`); never print, log or store anything else from it. Window titles never reach this crate (009).
- Never touch the user's Steam, its launch options or their games; give them the line to add instead.
- Never run gpu-screen-recorder for real (clips) and never change real volume (mixer) in checks.
- A config type change: derive `schemars::JsonSchema`, then `tools/nix-options/gen` and commit both.

## Gotchas
- Game mode is "a game is on screen"; the session is separate and outlives it (`session_grace_s`). Do not merge the two.
- `[gaming.overlay] place = "card"` parses but is a config error (not built).
- Desktop files are checked at most every 5 s, on the next window change or request.
- Patterns are regexes, checked by `Config::validate` at load and by `spectra config check` (an invalid one is a config error). Any other failed task still stops the daemon.
- Marks compare class names case-insensitively and keep your spelling.

## Live test
1. `nix develop -c cargo test -p spectra-gaming`; JS: `nix develop -c tools/game-test/run.sh`.
2. Daemon with a temp `SPECTRA_SOCKET`, `SPECTRA_CONFIG`, `XDG_STATE_HOME` (check config from the root AGENTS.md); `spectra game windows`, `spectra game why <class>`, `spectra game mark <class>` against it.
3. Gallery: `nix develop -c tools/gallery/render.sh <out> all Stats,GameStrip`; FPS needs vkcube on a private Xvfb (`-nolisten unix`) under spectra-mangohud with a temp XDG_STATE_HOME.
Details: docs/running.md (games, game overlay).

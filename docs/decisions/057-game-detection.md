# 057 Game detection that finds games by itself
Status: done · Source: you + inferred

**Decision:** Besides 008's three signals (content type `game`, Steam's environment on the window's process, `[gaming] games` class patterns), a window is a game when any of these holds (you: "an easy future proof solution that makes it easy to properly identify programs running as games"; Vintage Story wasn't detected):
1. **Desktop file:** the app's `.desktop` file has `Game` in `Categories` (Vintage Story, emulators, games from Steam, Heroic, Lutris). The window is matched to its desktop file by class (= desktop id or `StartupWMClass`, case-insensitive) or by its process' executable name (= the `Exec` command's name). Desktop files are read from `$XDG_DATA_DIRS`/applications and `~/.local/share/applications`, re-read when they change.
2. **Process ancestry:** a parent process carries Steam's environment (`SteamAppId`/`SteamGameId`), or is one of `[gaming] launchers` (default: gamescope, wine/wine64-preloader, proton, heroic, lutris, legendary, umu-run; process names).
3. **Your marks** (kept by the daemon in its state dir, `games.json`; no config edit):
   - **CLI only, no shortcut (you: "i dont want a keybind. make the cli more complex"):**
     - `spectra game` (no subcommand): interactive. Lists the open windows, numbered: app name (desktop file, else class), class, game or not and why (content type, steam, desktop, launcher, pattern, mark, unmark, not_games). You type one or more numbers to toggle them, `r` to refresh, `q` to quit; the list redraws after each step and shows which game mode currently sees.
     - `spectra game windows [--json]`: the same list once.
     - `spectra game mark <class|number>…`, `unmark <class|number>…`: several at once; a number refers to `windows`.
     - `spectra game reset <class>…`: drop a mark or unmark (back to the rules).
     - `spectra game marks [--json]`: what is marked and unmarked.
     - `spectra game why <class>`: which rule decides, step by step (also for apps not running: desktop file, patterns, marks).
     - `spectra game status`: the game on screen now (class, monitor, why), or none.
     - Window titles are never shown (009).

**Not games (inferred):** launchers are games by category but aren't one: `[gaming] not_games` (class patterns; default: steam, heroic, lutris, PrismLauncher, itch, bottles, minigalaxy). `unmark` and `not_games` win over every rule; `mark` wins over `not_games`.

**Built:** `crates/gaming`: `desktop.rs` (plain `[Desktop Entry]` reader: `Name`, `Categories`, `StartupWMClass`, `Exec`'s command basename after `env` and `KEY=VALUE`; `Hidden=true` masks; ids from up to two subdirectories as `dir-name`; the first file for an id wins, `$XDG_DATA_HOME` first). Window to entry: desktop id, then `StartupWMClass` (case-insensitive), then the process' executable basename or `comm` (Nix `.foo-wrapped` counts as `foo`) against `Exec`; only commands exactly one entry runs, and none of a short generic list (sh, bash, env, flatpak, steam, java, python, dotnet, mono, wine, xdg-open, ...), so `Exec=steam steam://rungameid/…` never claims the Steam client. Re-read (inferred): no inotify crate; on the next window change or request, at most every 5 s, each applications directory's resolved path and mtime are compared (a Nix profile switch changes the path; files added or removed change the mtime; an in-place edit does not). `procs.rs`: the window's own executable/comm, then up to 32 parents via `/proc/<pid>/stat` (stops at pid 1); a parent with the Steam variables (only those two, through `is_steam_env`) gives `steam`, a launcher name gives `launcher` (inferred: the window's own process counts too, as Wine runs a game as `wine64-preloader`; `comm`'s 15-byte cut matches a longer name). Cached per pid, dropped when the pid has no window. `marks.rs`: `games.json` in the state dir (`{marked, unmarked}`, written atomically; broken = none). Precedence (each rule checked in this order, first hit decides): unmark, mark, not_games, content type, steam (own process or a parent), pattern, desktop file, launcher. Defaults: `not_games` = `(?i)^steam$`, `(?i)^heroic$`, `(?i)lutris`, `(?i)prismlauncher`, `(?i)^itch$`, `(?i)bottles`, `(?i)minigalaxy`; `launchers` = gamescope, wine, wine64, wine-preloader, wine64-preloader, proton, heroic, lutris, legendary, umu-run. Protocol: `game_windows`, `game_marks`, `game_status`, `game_why`, `game_mark`/`game_unmark`/`game_reset` (bus `GameQuery`/`GameReply` by id, 2 s timeout). CLI: `crates/spectra/src/game.rs`; the interactive list clears the screen only on a terminal and toggles per class (a game gets unmarked, anything else marked); an empty line refreshes; EOF quits. A number argument is all digits (a class made of digits only can't be named). Live check 2026-11-20 (temp daemon): Vintage Story found by its desktop file without running; zen-beta, kitty, teams-for-linux not games.

**Matching (acceptance fix):** classes are compared squashed (lowercase letters and digits only) against the desktop id, `StartupWMClass` and `Name` ("Vintage Story" → vintagestory.desktop), and a process' names include the basenames of its first arguments without extension (`dotnet …/Vintagestory.dll` → vintagestory).

**Flaws:**
- **Desktop files lie sometimes:** a game tool (a mod manager, a map editor) with `Categories=Game` counts as a game until unmarked.
- **Matching a window to its desktop file can fail** when neither class nor executable name matches (some Java or Wine apps); the ancestry rule or a mark covers those.
- **Reading parents' environments** reads more of /proc (only the two Steam variables are looked at; nothing is logged or stored).

**Open:**
- none.

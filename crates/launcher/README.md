# spectra-launcher

The launcher module: the daemon side of the app launcher (SUPER + SPACE, `spectra:launcher`). It keeps the launch counts, builds the commands mode's rows, runs a chosen command and evaluates the calculator. The search UI and app list are in the shell.

## How it works now
- The daemon publishes `LauncherChanged` (`LauncherInfo`: counts, hidden ids, terminal argv, look, position, favourites, prefix, command rows, countdown) as `state.launcher`.
- Apps: the shell lists desktop entries and ranks them by fuzzy match on the name (`shell/modules/launcher/fzf.js`) and use count; apps whose name does not match come after, matched by keywords, generic name or comment (`modes.js` `rankByText`, 141); a launch sends `launched`, the daemon bumps the count and saves the counts to `<state>/launcher.json` (`{"counts":{"id":N}}`, bounded). The shell starts the app itself (`execDetached`, the session env from `SessionEnv`) in its own systemd scope `app-spectra-<id>-<random>.scope` under `app.slice` (`shell/core/AppScope.qml`, 169), so a restart of spectra.service leaves it running; without systemd-run or a user manager, or when systemd-run fails, it starts directly.
- Modes (prefix `>` by default): commands (DND, history, game/sharing mode, screenshots, recordings, wallpapers, then power, then `[[launcher.commands]]`), `>wall ` wallpapers (the one wallpaper picker: monitor chips, Pictures | Sets, Ctrl+Tab flips, Ctrl+S saves a set; `spectra:wallpaper` opens the launcher in it), `=` calculator (offline evaluator in `src/calc`, also inline when the search is arithmetic).
- Running a row: the shell sends `launcher_run { id }`; the daemon looks the argv up (never from the client) and runs it detached through the `Runner` port (`commands/runner.rs`), in its own scope named after the program, like an app.
- Power: `[launcher.power] actions`, `confirm` (count down `countdown_s`, default 5), `commands` (own argv per action); hibernate and firmware only when logind allows (probed off the start path, rows republished when it answers).
- Rules (127, 166): the action `launcher.power = "suspend"|"hibernate"|"shutdown"|"reboot"|"firmware"|"lock"` runs that row's command (its `commands` entry, else the default) whether or not `actions` lists it; lock goes to the lock, log out is refused, hibernate/firmware only when logind allows; a failure goes back to the rule (`ActionFailed`). Idle's `[idle.battery] suspend_after` uses it too.
- SUPER tap: two Hyprland binds on `SUPER_L` (`programs.spectra.hyprland.superTap`) send `spectra:launcher_tap_down` and, on a bare release, `spectra:launcher_tap` (Hyprland drops that release once another key or click came while SUPER was held); `spectra:launcher_interrupt` cancels. The shell (`SuperTap.qml`) forwards them as `launcher_tap`; the daemon's per-connection state machine (`src/tap.rs`) checks the interrupt, `[launcher.super_tap] hold_ms` and `when` (fullscreen: asked from Hyprland's `j/activeworkspace` at the release, the shell's Quickshell flag only if Hyprland doesn't answer in 150 ms, since that flag can stay set after a fullscreen window closed) and answers `launcher_toggle` (140).
- Look: `[launcher] look = "tint"|"filled"`, `position = "bottom"|"top"|"center"|"bar"|"corner"`, `favourites`, `hidden`, `terminal`.
- History: decisions 035, 051, 095 (docs/decisions/). 051 set the look over 035's, 095 added the modes.

## Files
- `src/lib.rs`: the run loop, counts load/save; `src/config.rs`: `[launcher]`, `[launcher.power]`, `[[launcher.commands]]`.
- `src/counts.rs`: launch counts; `src/tap.rs`: the SUPER tap; `src/commands/`: registry, power, runner; `src/calc/`: lexer, parser, evaluator.
- `src/feature.rs`: `LauncherFeature` (registers `launcher.power`); `src/action.rs`: that action.
- `shell/modules/launcher/`: data (Launcher, LauncherCommands, LauncherWallpapers, SuperTap, modes.js, fzf.js vendored).
- `shell/designs/minimal/launcher/`, `Launcher*.qml`: the visuals.
- `tools/launcher-test/`: bindings, modes, calculator e2e; gallery pages Launcher, LauncherPlaces, LauncherPlaces2, LauncherModes, LauncherScreen.

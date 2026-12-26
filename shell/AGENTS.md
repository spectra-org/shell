# shell: notes for agents
Read the root AGENTS.md first; this file adds the rules for the shell. Tier: stable.

## Rules
- `core/` and `modules/`: data only. `designs/<name>/`: all visuals. No visuals in a module, no daemon logic in a design.
- The time on screen comes from `core/WallClock.qml` (`minute`, `second`), never `SystemClock` or a timer of your own aimed at the next minute: both show the old time after a sleep.
- `core/Daemon.qml` handles `hello`, `state` and `error`; a module takes its own replies from `Daemon.message(msg)` (by `msg.type`) and drops them on `Daemon.reset()` (118).
- Contract objects (196): a module uses `Network {}` etc. from `contracts/` (generated: never edit; `tools/contracts/gen`), never Quickshell's service directly once its contract exists; a QML node outside `shell/` imports `Spectra.Contracts`, never a relative path into `shell/` (second singletons).
- A module never imports another module (shared ones aside); a design file never imports `Quickshell.Hyprland` (016; allow-list `tools/arch-allow.txt`, which may only shrink).
- Consistency: one strict size/spacing/type scale ([`kit: qml/designs/minimal/Look.qml`](https://github.com/spectra-org/kit/blob/master/qml/designs/minimal/Look.qml)), Theme colour roles only, no colour literals in designs.
- Scroll views (091): `StyledFlickable` / `StyledListView` from blocks (WheelScroll built in), or a `WheelScroll { view: ... }` inside a raw view; `crates/spectra/tests/scroll_views.rs` fails otherwise (allow-list with reasons there).
- One theme for every app (083): the daemon writes the resolved scheme and look to `$XDG_STATE_HOME/spectra/theme.json`; `core/ThemeFile.qml` -> Theme, Look read it watched. The shared parts (Theme, ThemeFile, Look, blocks, motion, AppWindow, accounts, modules/windows) live in the QML kit [`kit: qml`](https://github.com/spectra-org/kit/blob/master/qml) (its AGENTS.md); shell/ and the apps link them in, never copy them.
- Files under 300 lines (500 at most; `crates/spectra/tests/size_imports.rs`), one component per file, feature folders.
- Privacy: window titles never come from the daemon (009); the share picker's titles stay in its own process (`share-picker.qml`). Music track details never go to the daemon.
- Quickshell hot-reloads from the working tree: the user's running shell picks up every save. Keep QML loadable at every save.
- Look like Caelestia (layout, spacing, motion); show mockups before building anything visual (root AGENTS.md, Designs and mockups).
- Polkit (172): the password lives only in `PolkitField`'s TextInput until `take()` empties it and hands it to `Polkit.submit()`; never bind, log or send it, and never add a way to read the field from outside. Never let a check register a polkit agent on the real session or reach the real polkitd: run it in tools/sandbox with `DBUS_SYSTEM_BUS_ADDRESS` on a missing bus (the sandbox shares the system bus), or use the gallery's `FakeAuthFlow`.

## Gotchas
- The built-in default in `core/Theme.qml` must equal `crates/core/schemes/catppuccin-macchiato.json`.
- `state` holds the cached look (`cached: true`) until the daemon answers; check `Daemon.live` before treating it as the daemon's.
- `Daemon` re-sends `hello` after every config reload: report shell-side state again there.
- Light schemes exist: guard with `Theme.dark`; text on non-role colours uses `Look.onColour`.
- `shell/assets/fonts` is a git-ignored link from the dev shell; never commit it.
- Apps without an account (173): ask `core/AppAccounts` (bound from each app's own link), never `state.music`/`state.calendar`: the daemon's part has no accounts until the service answers, so it reads as "no account" at every start.
- The welcome (173): the module never imports another module; the design binds the facts in (`welcome/WelcomeFacts.qml`). Its window is an Overlay layer with the keyboard, unmapped (kept, not destroyed) while a step's window or another polkit agent's prompt is open (`appOpen`, `promptOut`): those must end up above it. Of two Overlay layers the one mapped later is on top, so it is never mapped again while Spectra's polkit sheet is up (`prompt`).
- Panels (`designs/minimal/panels`): pages of a fixed frame (the welcome, later settings): a page draws itself and may own the main button (`hasMain`, `mainText`, `main()`, `back()`); it scans or claims hardware only while `active`.
- The music, calendar, home and vault folders here are links into `apps/`, the kit parts links into [`kit: qml`](https://github.com/spectra-org/kit/blob/master/qml); edit them there.

## Live test
1. Gallery: `nix develop -c tools/gallery/render.sh <out> [filled|outlined|flat|all] <Pages>` (pages in `tools/gallery/pages/`; `GALLERY_SCALE=2` only for the checked pages); look at the PNGs, then delete `<out>`.
2. Installed-shell load: `nix build .#checks.x86_64-linux.shell-load` (the package's shell tree in qs on a headless sway, fails on any QML error; run it after touching imports, qmldirs or the package's file list; docs/running.md "shell-load check"). Shell load check with the daemon: a daemon on a temp `SPECTRA_SOCKET`/`SPECTRA_CONFIG` (check config from the root AGENTS.md)/`XDG_STATE_HOME`, then qs (`nix develop -c sh -c 'command -v qs'`) `-p shell/shell.qml` with `SPECTRA_LOCK_PREVIEW=1` for ~6 s, under `dbus-run-session` with `WAYLAND_DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE` and `DISPLAY` unset unless it targets a nested Hyprland; no QML errors.
3. Probes: `nix develop -c tools/scroll-test/run.sh` (wheel), `tools/placement-test/run.sh`, `tools/widgets-test/live.sh` (desktop widgets in a nested Hyprland: a drag over the cards, the expanding card; command in docs/running.md), `tools/share-test/run.sh`, `tools/game-test/run.sh`, `tools/window-map-test/run.sh [--gpu]` (the windows mapped only while shown, 148).
4. Polkit (172), by the owner: remove their own polkit-gnome unit, set `[polkit] enable = true`; the shell's log shows no "polkit: not registered". `pkexec true`: the sheet on the focused monitor with `org.freedesktop.policykit.exec`, the typing hidden, a wrong password shakes, Esc cancels (pkexec: "Not authorized"), the right one runs it. `systemctl restart <a unit>` with two wheel users: radio rows; a pick asks the other's password. Lock with `pkexec true` open: it is cancelled. Share a screen: "Hidden while the screen is shared". On the thinkpad (fprintd): the finger first ("Touch the reader", the countdown), a wrong finger shows pam_fprintd's error, after 30 s or 3 tries the password; enrolling a finger asks the password at once.
Details: docs/running.md (fast start, and each feature's entry).

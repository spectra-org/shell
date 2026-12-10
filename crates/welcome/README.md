# spectra-welcome

The welcome on the first login (173, WL1): a full-screen stepper over the focused monitor that walks through what config can't hold (sign-ins, the room, a finger) and a few read-only checks. The daemon keeps `welcome.json`, decides when it is due, runs the checks and starts `spectra-signed-in.target`; the shell draws the steps and opens the apps' own windows. It writes only app state, never config.

## How it works now
- **When:** `state.welcome.due` while `[welcome] enable` (default true), no `$XDG_STATE_HOME/spectra/welcome.json` with `done`, not closed this session, and no game, sharing or locked mode. The shell opens it a few seconds after it becomes due (after the lock at start's unlock). Esc closes it for this session; Skip all and Done write `welcome.json` (`version`, `done`, `at`, `skipped`). `spectra welcome` and the launcher row "Welcome" open it any time; `spectra welcome reset` forgets the file (it shows on the next login); `spectra welcome status` prints the part.
- **Checks (CK1):** run only while the welcome is open. Spectra owns `org.freedesktop.Notifications` (owner pid = the daemon; only with `[notifications] enable`), no other polkit agent (process names; only while the state's `polkit.enable` is true), a Secret Service (owner or activatable) and the default collection's `Locked` (read from the running owner by unique name), xdg-desktop-portal and its Hyprland backend (owner or activatable), the daemon's unit part of graphical-session.target. Only `NameHasOwner`/`GetNameOwner`/`ListActivatableNames`: nothing is D-Bus-activated. Each failing row has a line to copy; nothing is run or changed.
- **Your own checks:** `[[welcome.extra]]` `name`, `check` (an argv, no shell; exit 0 = OK; 5 s, no input, output dropped), `fix` (shown, never run), `help` (https).
- **Signed in (AS1, AS2):** `spectra-signed-in.target` (the home-manager module ships it) is started by the vault on its first unlock, by the daemon at login when `welcome.json` says done, on the welcome's Skip/Done, and after `signed_in_timeout_min` (10; 0 never) with a notification. `spectra after-unlock -- <cmd…>` waits for the target and execs the command (exec lines in hyprland.lua).
- History: decision 173 (docs/decisions/).

## Files
- `src/lib.rs`: the loop (due, ops, the timeout); `src/store.rs`: welcome.json; `src/units.rs`: the systemd port (`Units`) and `Systemctl`.
- `src/checks/`: the rows (`mod.rs`), the session-bus port (`bus.rs`, zbus adapter), `/proc` (`procs.rs`), the extras (`extra.rs`).
- Shell: `shell/modules/welcome/` (data), `shell/designs/minimal/welcome/` (the stepper); gallery page Welcome.

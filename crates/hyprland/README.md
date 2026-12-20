# spectra-hyprland

The Hyprland adapter: the only Rust code that talks to Hyprland. It turns Hyprland's sockets into bus events (windows, monitors, screen shares) and carries out the few dispatches the daemon needs (DPMS, focusing a notification's window). Swapping the compositor means replacing this crate.

## How it works now
- Sockets: `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/` (`.socket.sock` for requests, `.socket2.sock` for events); without them, or when the first fetch fails, the task ends with an error, and a failed task stops the daemon.
- Snapshot: `j/monitors` + `j/clients` parsed (`parse.rs`, pure) into `Snapshot` (monitors; windows with class, pid, content type, workspace, monitor, hidden); published as `WindowsChanged` at start and on every change. Event bursts coalesce (50 ms quiet, at most 250 ms); title-only events are ignored; an unchanged snapshot is not published.
- Screen shares (`cast.rs`): `screencastv2>>STATE,KIND,TARGET` lines go out as screencast events for `crates/sharing`. Hyprland names a window share by its title; the title is matched against `j/clients` here and only the window's address leaves (when exactly one window has that title), plus its rounding, rounding_power and border via `getprop` (again on `configreloaded`).
- Dispatches (Lua syntax): `Dpms(on)` -> `hl.dsp.dpms`, `FocusApp` -> `hl.dsp.window.move` (bring to the active workspace) and `hl.dsp.focus` by address (`focus.rs`, pure plan; titles never read).
- Lid (166): on `LidChanged` (logind's LidClosed, from crates/power) `lid.rs` plans: closed with another screen on, every workspace on the panel (`eDP`, `LVDS`, `DSI`) moves to the focused other screen (`hl.dsp.workspace.move`) and the panel goes off (`eval hl.monitor({ output, disabled = true })`); closed alone, `LockRequest` (logind suspends after, per HandleLidSwitch; the NixOS preset `programs.spectra.laptop.lid`); opened, the panel comes back (`disabled = false`; a runtime rule merged into a rule of that exact name, else Hyprland's defaults for it until a reload). The last other screen unplugged with the lid shut: the panel back on and lock. Config `[lid]`: `docked = "panel_off"|"nothing"`, `alone = "lock"|"nothing"`. logind's LidClosed rather than a `switch:Lid` bind: no bind to add, and it is the value logind itself acts on.
- Dock layouts (166 DK2): on `MoveWorkspaces` (crates/monitors restoring a remembered layout) each workspace is moved with `hl.dsp.workspace.move` (`lid::move_workspace`, shared with the lid), in order; a failed request is logged.
- Display settings (182, `src/displays/`): `HyprDisplays` is the `DisplayBackend` adapter for crates/monitors. It reads `j/monitors all` (`parse.rs`: modes, mirror, 10-bit from the format); applies a layout live with one `eval hl.monitor{…}` per output (`rules.rs`: every field named, since a partial rule merges with earlier ones; outputs turned on first, mirrors next, off last; `desc:` only for a unique non-empty description); keeps it by writing `$XDG_STATE_HOME/spectra/displays.lua` atomically (the same rules plus the global `spectra_displays`, which `eval` checks to tell whether hyprland.lua loads the file: `loaded`); moves workspaces with `hl.dsp.workspace.move`; exports Lua and Nix. Verified in a nested 0.57.2 (`tools/displays-test/facts.sh`): a dofile'd rule after the config wins at start and after a reload; eval'd rules are dropped on reload; Hyprland snaps the scale itself; unplugged workspaces come back only to the same connector.
- `capture_monitors()`: the monitors right now (focus, refresh rate, scale) for the recorder and monitor shots; handed to `crates/capture` as a function by the daemon.
- Special workspaces have no id in Hyprland 0.57.1; one is made from the name.
- The shell talks to Hyprland on its own through `Quickshell.Hyprland` in `shell/modules/` (never in designs).
- History: decisions 009 (screen share from the screencast event; titles stay here), 016 (Hyprland now, contained in one crate), 104 (focus a notification's window) (docs/decisions/).

## Files
- `src/lib.rs`: the loops (windows, casts, dispatch) and `capture_monitors`; `src/feature.rs`: the daemon feature
- `src/ipc.rs`: socket access; `src/parse.rs`: JSON -> Snapshot
- `src/cast.rs`: screencast lines, title -> address, window look
- `src/focus.rs`: which window a notification focuses, and the dispatches
- `src/lid.rs`: the lid's plan and `[lid]`
- `src/displays/`: the display settings adapter (`mod.rs`), `rules.rs` (the Lua rules, the file, exports), `parse.rs` (`j/monitors all`)
- `tests/fixtures/`: recorded `j/clients` and `j/monitors`

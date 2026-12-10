# hyprland: notes for agents
Read the root AGENTS.md first; this file adds the rules for hyprland. Tier: stable.

## Rules
- The only Rust code that talks to Hyprland (016); a new Hyprland need goes here, behind a bus event, never in another crate. Depends on `spectra-core` only among Spectra crates.
- Privacy (009): window titles never leave this crate. Not in `Snapshot`, not on the bus, not in logs or debug lines; a window share leaves as an address only.
- Dispatches use the Lua syntax (`hl.dsp.*`), never the old `dispatch name args` form.
- Never dispatch to the user's real Hyprland, never DPMS, never focus or move their windows; tests use the fake socket in `lib.rs`.
- Compositor bugs: a nested Hyprland only, started with `HYPRLAND_NO_SD_VARS=1 HYPRLAND_NO_SD_TARGET=1` and a PATH dir first with no-op `systemctl` and `dbus-update-activation-environment` (`#!/bin/sh` + `exit 0`); talk to it only via `hyprctl -i <its instance>`, screenshots only on its WAYLAND_DISPLAY.

## Gotchas
- Event lines are bytes: titles may be invalid UTF-8; the reader must survive that.
- `j/binds` under the Lua config (0.57.1) carries no global's name except in `description`; verified on a nested Hyprland (173).
- Hyprland 0.57.1 sends a window share's title, a region share's monitor only (no box), a workspace share's name.
- Special workspaces have no `id` (null or missing); `parse.rs` makes one from the name.
- Only the initial fetch is fatal; later failed fetches are logged and the loop goes on; an event-socket EOF ends the task with `Err`.
- `eval` (the lid's `hl.monitor`) needs the Lua config; it was read in the 0.57.1 source, never sent to a real Hyprland (the fake socket only).
- `activewindow` still refreshes (focus changes the snapshot); pure title events do not.

## Live test
1. `nix develop -c cargo test -p spectra-hyprland`.
2. With the share picker: `cargo test -p spectra-share-picker -p spectra-hyprland`.
3. Real compositor behaviour: a nested Hyprland as in Rules, the daemon pointed at it (its `HYPRLAND_INSTANCE_SIGNATURE`, temp `SPECTRA_SOCKET`/`SPECTRA_CONFIG`/`XDG_STATE_HOME`), under `dbus-run-session`.
Details: docs/running.md (share indicator, share picker).

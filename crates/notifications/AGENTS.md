# notifications: notes for agents
Read the root AGENTS.md first; this file adds the rules for notifications. Tier: stable.

## Rules
- A feature module: depends on `spectra-core` only among Spectra crates (plus anyhow, serde, serde_json, schemars, png, zbus).
- Never claim the session bus notification name: it is the user's running server. Tests that serve D-Bus run only on a private bus (`dbus-run-session`, `SPECTRA_PRIVATE_BUS=1`, with `WAYLAND_DISPLAY`, `DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE` unset).
- Live checks keep `[notifications] enable = false` unless the check is about notifications, and then only on a private bus. Running it for real needs Caelestia stopped first (one owner of the name).
- Never run `notify-send` for real.
- The sender is untrusted: validate image data and sizes before decoding (`images.rs`).
- Rules match exact keys only; no text matching (027).
- zbus features are listed to match what the tests use: one zbus build for `cargo build` and `cargo test`, or every crate above it builds twice (109).

## Gotchas
- Disabled, the loop still runs: DND keeps working and persisting; nothing touches D-Bus or `notifications.json`.
- A failed bus connect or a taken name is logged once and the module idles; it never fails the daemon.
- `HistoryChanged` only bumps `history_rev`; the shell fetches the history itself.
- "grouped" as a history look is a config error now (dropped in 091).
- KNotifications apps (kdeconnectd) ask for the capabilities once per process: switching the server (or `reply`) while they run leaves them on the old answer until they restart. Without `inline-reply` they send "Reply" as a plain action (`inline-reply` key) that opens their own window.
- An empty reply means "open your own reply window" to KNotifications: the shell never sends one and the loop drops it.
- No xdg activation token on click yet (Quickshell 0.3.2 has no QML API); focus goes through Hyprland.

## Live test
1. `nix develop -c cargo test -p spectra-notifications`.
2. Build the test binary, then `env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE dbus-run-session -- env SPECTRA_PRIVATE_BUS=1 <bin> private_bus --ignored --test-threads=1`.
3. `nix develop -c tools/gallery/render.sh <out> all History,HistoryStacks,HistoryCaelestia,PopupsReply,HistoryReply`; wheel probe `nix develop -c tools/scroll-test/run.sh`.
Details: docs/running.md (notifications, notification click, history panel, history look, do not disturb).

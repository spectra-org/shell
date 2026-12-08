# idle: notes for agents
Read the root AGENTS.md first; this file adds the rules for idle. Tier: experimental.

## Rules
- A feature module: depends on `spectra-core` only (plus anyhow, serde, serde_json, schemars); no other Spectra crate. It only publishes events: locking is crates/lock's, DPMS dispatch crates/hyprland's, the backlight crates/brightness's, suspend crates/launcher's.
- The shell measures, the daemon decides: keep the decision logic in Rust, the QML data-only.
- Never dispatch DPMS or lock the session in checks; never send idle reports to the user's daemon (default socket).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- Off by default (`mode = "off"`), so idle reports are ignored unless a config turns it on.
- Timeouts are minutes in `[idle]` but seconds in `[idle.battery]` and in `state.idle`.
- Dim and suspend only on battery: they read `state.power` (another feature's part, from the bus); without crates/power they never happen.
- The suspend stage publishes `Event::Action { kind: "launcher.power" }` with the cause `idle.battery.suspend_after`; never let a check reach a real suspend (the launcher's runner runs systemctl).
- 0 means never for either stage; each stage is reported separately.
- Context mode default exceptions are gaming and sharing; every `ModesChanged` re-evaluates, so an exception ending while idle fires the actions at once.
- `Dim` events reach the panel's backlight through crates/brightness: live checks keep `[brightness] enable = false`.
- `Dpms` events go straight to Hyprland via crates/hyprland: a check daemon with `HYPRLAND_INSTANCE_SIGNATURE` set would turn the real screens off.
- After a daemon restart the screens' state is unknown; the first `idle:false` sends DPMS on.

## Live test
1. `nix develop -c cargo test -p spectra-idle`.
2. Run the daemon on a temp `SPECTRA_SOCKET`, `SPECTRA_CONFIG` (`[idle] mode = "timer"`, the safe check keys off), temp `XDG_STATE_HOME`, without `HYPRLAND_INSTANCE_SIGNATURE`; send `{"type":"idle","stage":"lock","idle":true}` on the socket.
3. Check the daemon log/state for the lock request; no shell or Hyprland of the user's session is reached.
Details: docs/running.md (no own entry; see lock).

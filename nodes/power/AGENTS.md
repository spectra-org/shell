# power node: notes for agents
Read the root AGENTS.md and crates/power/AGENTS.md first. Tier: experimental.

## Rules
- The node's code is in `crates/power/src/node/` (the factory is listed in `crates/spectra/src/nodes.rs`); this folder has node.toml and the popout.
- Never send `act` (suspend, power off, reboot) to a node on the real system bus, and never `set_profile` either: tests use the fake port, checks a private bus (`DBUS_SYSTEM_BUS_ADDRESS`; tools/sandbox alone keeps the host's system bus) with `fake-power` and `fake-radios` (logind, which only logs).
- The glyph rule is in two places: `node/item.rs` (the bar) and `shell/designs/minimal/battery/BatteryRules.qml` (the popout and the lock).

## Live test
1. `nix develop -c cargo test -p spectra-power`.
2. `nix develop -c tools/router-test/load.sh`.
3. Gallery: `Battery`, `StatusPill`, `LockDevices`, `LockPower`.
4. `nix develop -c tools/battery-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra, fake-radios and fake-power): the item through discharging, charging and critical, the notices, the popout's profile switch, the lock card and `spectra graph`.

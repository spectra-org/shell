# power: notes for agents
Read the root AGENTS.md first; this file adds the rules for power. Tier: experimental.

## Rules
- A feature module: depends on `spectra-core` only among Spectra crates, plus `zbus` (UPower, power-profiles-daemon), anyhow, serde, serde_json, schemars.
- Ports and adapters: the loop (`run.rs`) knows only `port::Backend`; `dbus/` is the one adapter, the tests use a fake. Decisions go in the loop, `warn.rs` or `kinds.rs`, never in the adapter.
- Never write to the real system bus in checks: the only write is the profile (`ActiveProfile`). Live checks point `DBUS_SYSTEM_BUS_ADDRESS` at a private dbus-daemon (a config with no service dirs) and serve `examples/fake-power.rs` there; the fake refuses to run without that variable.
- Missing UPower or power-profiles-daemon, or a hung bus (3 s), leaves that half quiet; nothing here may fail the daemon.
- No built-in action at low or critical (you, 166: "warn only"); rules do the rest (`launcher.power`, `power.profile`).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- The first `PowerChanged` has `before: None`: triggers never fire on it (no crossing at the daemon's start).
- Warnings: the daemon's start warns when already low; a config reload does not (`Warner::new(!ctx.first)`).
- `power.source = "ac"` holds on a desktop (no battery, not on battery).
- The lock keeps its own UPower probe (`crates/lock/src/upower.rs`): it must answer before the lock's first view, without waiting for this feature (which may be off).

## Live test
1. `nix develop -c cargo test -p spectra-power`.
2. In `tools/sandbox`: start `dbus-daemon --config-file=<a config with no servicedir> --print-address`, export `DBUS_SYSTEM_BUS_ADDRESS`, run `fake-power --percent 17 --drain`, the daemon and `spectra status`: `state.power` follows; the low notice comes at 15 %.
3. `nix develop -c tools/gallery/render.sh <out> filled Battery`.
Details: docs/running.md (power).

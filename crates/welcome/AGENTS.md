# welcome: notes for agents
Read the root AGENTS.md first; this file adds the rules for welcome. Tier: experimental.

## Rules
- A feature module: `spectra-core` plus serde, serde_json, schemars, zbus; no other Spectra crate. Binds come from crates/hyprland over the bus (`BindsQuery` / `BoundGlobals`, names only); polkit's `enable` from the state's `polkit` part.
- Writes only `welcome.json`; never config.toml, never Hyprland's config. Fix lines are shown, never run.
- Checks never D-Bus-activate anything: name-owner queries and `ListActivatableNames` only; a property is read only from an owner already running, by its unique name. Extras run only while the welcome is open (`shown`/`check`), never at daemon start.
- systemctl only through the `Units` port; tests use the fakes in `src/tests/fakes.rs`. Never start `spectra-signed-in.target` on the real user manager from a check.
- `src/keys/globals.rs` is generated: `tools/globals/gen` after a GlobalShortcut or a docs/running.md bind changes (the test fails until then).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- Lua binds show no target in `j/binds` (0.57.1: `dispatcher` `HL.Dispatcher(global)`, `arg` a Lua reference): only a `description = "spectra:<name>"` names it. Function binds (`function: 0x…`) and binds in scripts are invisible: the step says "looks unbound", never "broken".
- The timeout and the start at login run only at the daemon's start (`ctx.first`), not after a config reload.
- The notification check compares the owner's pid with the daemon's: under tools/dev the daemon is the owner only while no other notification server runs.
- Without systemd (tools/sandbox, a VM test) systemctl fails: logged, nothing else.

## Live test
1. `nix develop -c cargo test -p spectra-welcome -p spectra-hyprland`.
2. `nix develop -c tools/gallery/render.sh <out> all Welcome` and look at the PNGs.
3. `nix develop -c tools/welcome-test/run.sh` (in tools/sandbox: a daemon with a fake Hyprland and `[[welcome.extra]]` fake commands; `shown`, then the keys and checks are checked).
4. Live (by you): a fresh `welcome.json`-less login, the vault step, Skip all, `systemctl --user is-active spectra-signed-in.target`.
Details: docs/running.md (welcome).

# welcome: notes for agents
Read the root AGENTS.md first; this file adds the rules for welcome. Tier: experimental.

## Rules
- A feature module: `spectra-core` plus serde, serde_json, schemars, zbus; no other Spectra crate. Polkit's `enable` from the state's `polkit` part.
- Writes only `welcome.json`; never config.toml, never Hyprland's config. Fix lines are shown, never run.
- Checks never D-Bus-activate anything: name-owner queries and `ListActivatableNames` only; the Secret Service is asked (`ReadAlias("default")`, the collection's `Locked`) only through an owner already running, by its unique name.
- A row claims only what was read: the keyring row is left out when its owner did not answer, and a fix line names a provider only when that provider owns the name (the PAM line only for GNOME Keyring). Tests: the fakes; `WELCOME_TEST_KEYRING=1 tools/welcome-test/run.sh` against a throwaway gnome-keyring on the sandbox's bus, never the real keyring. Extras run only while the welcome is open (`shown`/`check`), never at daemon start.
- systemctl only through the `Units` port; tests use the fakes in `src/tests/fakes.rs`. Never start `spectra-signed-in.target` on the real user manager from a check.
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- The timeout and the start at login run only at the daemon's start (`ctx.first`), not after a config reload.
- The notification check compares the owner's pid with the daemon's: under tools/dev the daemon is the owner only while no other notification server runs.
- Without systemd (tools/sandbox, a VM test) systemctl fails: logged, nothing else.

## Live test
1. `nix develop -c cargo test -p spectra-welcome -p spectra-hyprland`.
2. `nix develop -c tools/gallery/render.sh <out> all Welcome` and look at the PNGs.
3. `nix develop -c tools/welcome-test/run.sh` (in tools/sandbox: a daemon with `[[welcome.extra]]` fake commands; `shown`, then the checks are checked).
   `nix develop -c tools/welcome-ui-test/run.sh` (off-screen: the steps fixed at open, the frame's places on every step).
   Layers (when the polkit sheet's layer changes; the welcome itself is a window now): `nix shell nixpkgs#labwc nixpkgs#wlr-randr nixpkgs#wtype -c nix develop -c tools/welcome-test/layers.sh` (a nested Hyprland in a headless labwc, in tools/sandbox).
4. Live (by you): a fresh `welcome.json`-less login, the Wi-Fi step on Wi-Fi only, the vault step, adding a finger (polkit asks), Skip all, `systemctl --user is-active spectra-signed-in.target`.
Details: docs/running.md (welcome).

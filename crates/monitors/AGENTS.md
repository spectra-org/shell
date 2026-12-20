# monitors: notes for agents
Read the root AGENTS.md first; this file adds the rules for monitors. Tier: stable.

## Rules
- A feature crate: depends on `spectra-core` only among Spectra crates; never on another feature crate.
- Name monitors by role or stable selector in config and remembered choices, never by connector alone; a new widget key takes the same spec forms.
- Before assuming which monitor a widget is on, read the user's `~/.config/spectra/config.toml` (read-only).
- A config type change: derive `schemars::JsonSchema`, then `tools/nix-options/gen` and commit both.

## Gotchas
- `widget_menu` off sets remembered picks aside without deleting them; turning it on brings them back.
- A widget id from a client must be short, lowercase, no paths (`valid_widget`); anything else is ignored.
- `main` falls back to the largest monitor; positional roles may be none on a single monitor, and consumers must cope.
- Dock layouts never restore on a run's first snapshot (a desktop that never changes is never moved); a test needs a set, another set, then the first again. They key monitors by stable spec, so two identical monitors without serials at two desks share a layout.
- Roles publish only on change; a test waiting for `RolesChanged` after an unchanged snapshot waits forever.

## Live test
1. `nix develop -c cargo test -p spectra-monitors`.
2. `nix develop -c tools/gallery/render.sh <out> all RuntimeChoices` and look at the map.
3. Daemon on a temp `SPECTRA_SOCKET`/`SPECTRA_CONFIG`/`XDG_STATE_HOME` with `[monitors] widget_menu = true`: send `{"type":"widget_monitor","widget":"media","monitor":"<connector>"}`, check `spectra status` and the temp `monitors.json`.
4. Display settings (182): never against the real Hyprland or monitors (no `spectra displays` on the user's daemon, no hyprctl to their instance). `nix develop -c tools/displays-test/live.sh` runs it end to end in a nested Hyprland on headless outputs (try and revert, keep and the file, a profile back after a replug, the window rescue, export); `tools/displays-test/hyprsplit.sh <init.lua> <bin dir> <out>` the window rescue under hyprsplit (init.lua from `nix build github:shezdy/hyprsplit#hyprsplitlua`); `tools/gallery/render.sh <out> filled DisplaysSettings,DisplaysPrompts` for the looks.
Details: docs/running.md (runtime choices).

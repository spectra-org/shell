# rules: notes for agents
Read the root AGENTS.md first; this file adds the rules for reactions. Tier: experimental.

## Rules
- A feature crate that knows no feature: `spectra-core` plus serde, schemars, toml, chrono, rustix (and `spectra-router`, `spectra-contracts` for the `modes` node, `src/node.rs`). Kinds and settings come from `Feature::reactions()`; never name a feature's kind in code here (the presets' TOML and the tests' `testkit` may).
- The engine (`src/engine/`) stays a plain state machine: events and `Instant`s in, `Out`s out; waiting, spawning and commands live in `task.rs`/`command.rs`. Test it without a runtime.
- Today's reactions must not change: `crates/spectra/tests/reactions.rs` runs the real features; keep it passing, add a case when a feature moves to settings.
- A feature moving from `ModesChanged` to settings: register the setting, read its old config key into `mode_set` (sugar, with a `config: <key>` source), consume `Event::Settings`, one feature per commit.
- `run` never goes through a shell; never add a string-command form.
- Privacy: trigger data carries only what the feature already puts in state (no window titles, no notification text).
- Config types derive `schemars::JsonSchema`; after a change run `tools/nix-options/gen`.

## Gotchas
- `ModesChanged` comes before the `Settings` of the same change; a feature reading both sees the modes first.
- A config reload restarts the engine: manual settings, hysteresis and rate pauses reset (as the old modes task did).
- `[modes.<name>]` maps are `BTreeMap`s: your own modes are defined in name order (ties in priority go to the later name).

## Live test
1. `nix develop -c cargo test -p spectra-rules` and `-p spectra --test all reactions`.
2. A daemon on a temp `SPECTRA_SOCKET`/`SPECTRA_CONFIG` (the check keys off) with a `[modes.meeting]` and a rule `on = { "mode.start" = "meeting" }` running `true`; `spectra mode meeting on` and read the daemon log (`rules: …`).
Details: docs/running.md (reactions).

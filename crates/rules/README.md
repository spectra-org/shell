# spectra-rules

Reactions (decision 127): **modes** are levels that hold settings while on; **rules** are edges that fire one-shot actions. Everything is config data over the kinds the features register; no feature owns it, and the core only carries the registration types (`spectra_core::reactions`).

## How it works now
- Features register kinds in `Feature::reactions()`: conditions (`game.active`, `sharing.active`, `lock.locked`), settings (`stats.panel`, `idle.hold`) and settings their own keys add to a mode (`[idle] except_modes` → `idle.hold` on those modes). The daemon merges them (`features::registry`) and compiles the config against them.
- Presets `gaming`, `sharing`, `locked` (`presets/*.toml`, embedded) are on by default (`[reactions] presets`). A `[modes.<name>]` of a preset's name changes it key by key (`set` per setting).
- Modes: on by hand (`spectra mode <name> on|off|auto`, unless `manual = false`) or while `active_while` holds, with `start_after_ms`/`stop_after_ms` hysteresis. The engine publishes `ModesChanged` (same order as before: gaming, sharing, locked, then your modes by name), then `Event::Settings` per feature on change. Conflicts: highest `priority` wins, equal → the mode defined later (presets in order, then yours by name).
- Schedules (136) are modes on the clock: `time = "06:00-11:00"` (or `{ from, to }`), ends `"HH:MM"`, `"sunrise"`, `"sunset"` with an offset (`"sunset-30m"`); across midnight when `to < from`; a `days` beside a time window in the same `all` is judged on the day the window started (Fri 22:00-02:00 runs into Saturday). Sun times are computed locally (`src/sun.rs`, NOAA formulas) from `[reactions] location = "lat,lon"`; a sun end without it leaves the mode or rule out with a warning. The engine sets a deadline at the next window boundary (on the minute) and keeps a 20 s poll for suspend, clock and zone changes; `explain` shows each clock mode's `next` flip and the overall `next_change` (assuming the other modes stay as they are). Slots of one priority whose clock-only conditions never hold together (checked minute by minute over a week at each solstice and equinox) get no conflict note in `rules check`.
- Random values (136): a `set` value `{ random = [a, b, c], every = "45m" }` (`s|m|h`, 1 min to 7 days; each choice checked against the setting's type) is rolled by the engine when the mode starts winning that setting and again every `every` while it wins (outranked: the timer waits, it rolls when it wins again); never the same value twice in a row; the feature only sees the pick. The last pick per `<mode>/<setting>` is saved in `<state>/spectra/rules.json`, so a restart or config reload keeps a pick until it is due (without `every`: for a day). Dice injected (`Engine::with_rng`) for tests. `explain` shows each pick, when it was rolled and the next roll.
- Settings are applied by the features when their resolved value changes: whatever the user changes by hand in between stays until the setting's next scheduled change (136).
- Rules: `on` (core: `mode.start`/`mode.stop` with a mode name or none, `daemon.start`; or a feature trigger), `when` (all hold), `then` in order in their own task. Core actions: `mode.on|off|auto`, `run`, `notify`, `delay`; feature actions go out as `Event::Action`.
- `run`: the program directly (PATH, no shell, stdin closed), env + `SPECTRA_RULE`, `SPECTRA_TRIGGER`, `SPECTRA_EVENT` (trigger data, JSON), own process group killed at `timeout_ms` (10 s default, 600 s max); output to the log cut at 4 KiB; `wait = true` holds the rule's next action.
- Loops: a rule never fires on an event whose cause chain holds it; chains deeper than 4 are dropped; more than 20 firings in 10 s pause a rule until the config reloads (with a notice). A failed action is logged and a notice shown at most once per rule per 10 min; the engine never stops the daemon.
- Lenient (094): a bad mode, setting, action or rule is left out with a warning in `state.config_warnings`.
- Privacy is wired through the rules too: the sharing preset's `sharing` mode and its hidden `privacy` mode (on with `sharing.held`, the first moment of a share) hold the `privacy.*` settings; weakening one is a PRIVACY WARNING in every check, the state and `explain`.
- Share privacy (130): `[privacy.share] hide` is sugar over that preset (`compile/share.rs`): an item left out takes its settings out of the preset's modes before the config's `[modes]` merge (so `[modes.privacy]` keys still win) and is a privacy warning; the items and their settings are `[items.*]` in `presets/sharing.toml`. `window_shares = "relaxed"` fills the preset's hidden `share-window` mode (priority 150, on with `sharing.window_only`). The per-share override is the hidden `share-override` mode (priority 200, on while the sharing mode is): `engine/share.rs` rewrites its `set` on `privacy_override` (`Event::PrivacyRequest`, only `live` items, never during the hold), clears it when the mode stops, and publishes `state.share_privacy`.

## Example
```toml
[modes.meeting]
label = "Meeting"
priority = 50
set = { "idle.hold" = true }

[[rules]]
name = "meeting-note"
on = { "mode.start" = "meeting" }
when = [{ time = { from = "08:00", to = "19:00" } }, { days = ["mon", "tue", "wed", "thu", "fri"] }]
then = [{ run = { program = "obs-cmd", args = ["scene", "switch", "Camera"], timeout_ms = 5000 } }]
```

## Files
- `src/model/`: the config types (`Reactions`, `ModeDef`, `Rule`, `Cond`, `Trigger`, `Action`, `Command`, `Raw`).
- `src/compile.rs`: config + presets + registry → `Compiled` with warnings and check notes.
- `src/engine/`: the state machine (`eval` conditions, `modes` + settings, `fire` rules, `schedule` the clock: sun, next boundary, next change, `random` the picks); `src/task.rs` the task around it (writes `rules.json`); `src/command.rs` `run`; `src/sun.rs` sunrise/sunset; `src/model/time.rs` window ends.
- CLI (crates/spectra/src/cli/rules.rs): `spectra rules list [--json] [--kinds]`, `check [file]`, `explain [name] [--json]` (the daemon answers `rules_explain` from the engine).
- `src/node.rs`: the `modes` node ([nodes/modes](../../nodes/modes/README.md), `modes@1`): follows `ModeStatesChanged`, sends the client's `mode` message.
- `src/user.rs`: the user's `rules.d/*.toml` (load, fingerprint for the watcher); config names are locked against it.
- Not yet: home `[react]` as rules (needs home.call/home.restore in the home protocol), typed Nix options for conditions, triggers and actions.

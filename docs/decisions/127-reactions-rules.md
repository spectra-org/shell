# 127 Reactions: rules, triggers, actions, user modes
Status: accepted (build after refactor round 3, 125) · Source: you (2026-11-25: reactions completely modular and customizable instead of hard-coded; triggers, optional conditions and actions, each published by the features; modes user-defined, gaming and sharing shipped presets made of the same rules; typed, schema-backed data in TOML/Nix, exported as JSON Schema and JSON, no scripting; commands typed, never a shell string; no priorities given); you (2026-11-25, after testing): privacy wired through the rules too, not hard-wired, warned about when weakened; an `audio.capture` condition for calls; names that live in Spectra's state (wallpaper sets and files, vault accounts, Obsidian vaults, Home areas and scenes, modes toggled by hand) are soft references: never a config-check failure, resolved when the rule fires, skipped with a log line and a notice when missing, shown in `explain`; user rules outside Nix in a folder Home Manager does not manage, same typed format, watched live, config rules and modes locked against it, a later settings-app editor for that folder only + inferred (everything below: names, semantics, the plan)

**Decision:** one declarative reactions layer, owned by no feature. Supersedes the "few hard-coded modes" of 020 and its open conflict rule; 006, 007, 020's catalog stay the "why".

## Model
Two shapes, kept apart on purpose:
- **Modes are levels.** A mode is on while its condition holds (or by hand), and while on it **holds settings** (`set`). Settings are state, so turning a mode off needs no undo: the setting is recomputed from the modes still on, else the feature's own config.
- **Rules are edges.** A trigger (an event) plus conditions fires one-shot **actions** (pause media, a scene, a command, a mode on/off). A rule that wants a held state defines a mode instead.

```rust
// crates/rules (spectra-rules): engine + types; core only gets the registration types.
struct Reactions { presets: Vec<String>, modes: BTreeMap<ModeName, ModeDef>, rules: Vec<Rule> }

struct ModeDef {
    label: Option<String>, icon: Option<String>,
    priority: i32,                 // settings conflicts: higher wins (default 0)
    manual: bool,                  // `spectra mode <name> on|off|auto` allowed (default true)
    active_while: Option<Cond>,    // auto: on while this holds; None = by hand or by rules only
    start_after_ms: u32, stop_after_ms: u32,   // hysteresis (default 0)
    set: BTreeMap<SettingKey, Value>,          // held while on; typed per key by its feature
    on_start: Vec<Action>, on_stop: Vec<Action>,
}

struct Rule {
    name: String, enable: bool,    // name: unique, the id in logs and `explain`
    on: Trigger, when: Vec<Cond>,  // when: all must hold
    then: Vec<Action>,             // in order
    debounce_ms: u32, cooldown_ms: u32,
}

enum Cond {                         // externally tagged, one key per table
    Mode(ModeName), Not(Box<Cond>), Any(Vec<Cond>), All(Vec<Cond>),
    Time { from: Clock, to: Clock }, Days(Vec<Weekday>),
    Feature { kind: Kind, params: Value },   // "focus.class", "monitor.connected" …
}
struct Trigger { kind: Kind, params: Value }  // "game.start", "notification" …
enum Action {
    ModeSet { mode: ModeName, to: Manual },   // "mode.on" / "mode.off" / "mode.auto"
    Run(Command), Notify { title: String, body: Option<String> }, Delay { ms: u32 },
    Feature { kind: Kind, params: Value },    // "media.pause", "home.call" …
}
struct Command { program: String, args: Vec<String>, env: BTreeMap<String, String>,
                 cwd: Option<PathBuf>, timeout_ms: u32 /* 10_000, max 600_000 */, wait: bool }
```
`ModeName` replaces the closed `Mode` enum (`[a-z][a-z0-9_-]*`); the wire keeps `modes: ["gaming", …]` as strings, so it stays v1 (additive). `Kind` is `<feature>.<name>`; `params` is `Value` in the engine but checked at load against the type the feature registered (below), so the data is still typed end to end. A parameterless kind may be written as a bare string (`on = "game.start"`).

## Features register, core stays generic (125)
`Feature` gains one method, default empty:
```rust
fn reactions(&self) -> Registry {
    Registry::new()
        .trigger::<GameStart>("game.start", "A game appears on screen")
        .condition::<GameActive>("game.active", "A game is on screen", |p, state| …)
        .action::<Pause>("media.pause", "Pause the playing players")
        .setting::<bool>("stats.panel", "The stats panel shows", false)
}
```
Each kind is a Rust type deriving `Deserialize` + `JsonSchema` (doc comment = its docs) and a one-line `describe` template ("When a game starts on {monitor}") for the settings view. Triggers are published as `Event::Trigger { kind, data, cause }`; actions reach the feature as `Event::Action { kind, params, cause }` (like `Event::Client`, 118 phase 7); resolved settings as `Event::Settings(feature, map)`, one per feature, only on change. Conditions are predicates over the state parts (125 A), evaluated by the engine from its state copy. Core owns only the generic kinds: `mode.start`/`mode.stop` triggers, `time.at`, `daemon.start`; conditions `mode`, `not`, `any`, `all`, `time`, `days`; actions `mode.*`, `run`, `notify`, `delay`. Core names no feature (125's rule holds). Privacy rules stay in the features: `focus.class` matches the class, never a title (009); `notification` matches app name and urgency, never the text (020); trigger data carries only what the feature already puts in state.

## Today's reactions as presets
`presets = ["gaming", "sharing", "locked"]` by default; each is shipped TOML of the same types, embedded like the scheme. Today's keys stay and are read as **sugar**: the feature turns them into settings/rules at load, shown in `rules list` with their source (`config: media.pause_on_lock`), so every existing config behaves the same.

| Hard-coded today | As data |
|---|---|
| `core/modes.rs`: game on screen → gaming; share → sharing; `LockChanged` → locked | `active_while = "game.active"` / `"sharing.active"` / `"lock.locked"` (locked: `manual = false`) |
| `stats`: samples and shows the panel while gaming | gaming `set "stats.panel" = true` |
| `notifications`: popups hidden while sharing (and `ShareHold`) | the sharing preset's `privacy` mode (on with `sharing.held` or `sharing`) holds `privacy.notifications` (built: also lock, wallpaper picker, music, calendar; vault and the safe wallpaper with `sharing`) |
| `idle`: `except_modes = [gaming, sharing]` | gaming, sharing `set "idle.hold" = true` (from the key) |
| `media`: `pause_on_lock`, `pause_on_idle` | rules `lock.start` / `idle.screens_off` → `media.pause { restore = true }` (only when the key is on) |
| `modes.<m> = "hidden"` in media, weather, osd, music, home, vault | `set "<feature>.view" = "hidden"` on that mode |
| calendar `sharing = "busy"`, music/vault `sharing` privacy | sharing `set "calendar.view" = "busy"` …; the clients still send it to the apps as `host` privacy |
| `[wallpaper.modes]` (+ 120 picks) | `set "wallpaper.image" = "<path>"` on that mode |
| theme ignores the sharing wallpaper (`follow.rs`) | the safe wallpaper's path is held in `follow.rs`; `theme.hold` stays a general setting no preset sets (2026-11-26) |
| home `[react] sharing/lock/gaming = { on, off }` | `mode.start`/`mode.stop` rules → `home.call` / `home.restore` |
| not reactions, unchanged: `lock.privacy` (what the lock screen shows), `gaming.dock`, the sharing indicator | — |

Privacy is wired through the reactions too (you, after testing): the `sharing` preset brings two modes, `sharing` (theme.hold, privacy.vault, privacy.share_wallpaper) and a hidden helper `privacy`, on from the first moment of a share (`sharing.held`, the old ShareHold) and while sharing, holding privacy.notifications, privacy.lock, privacy.wallpaper, privacy.music, privacy.calendar; each feature registers its setting and reads only it. Nothing stops a config from weakening them, but every weakening (a changed preset key, the sharing preset off, a mode at priority ≥ 100 setting one differently) is a PRIVACY WARNING in `spectra rules check`, `spectra config check` (so in checkConfig at build time), `state.config_warnings` and `explain`. Kept as local safety nets: the notifications' "bus lagged: hide until the next privacy change", and the wallpaper's exposure-based safe picture (`ShareExposure`, independent of modes). The parked "sharing privacy redesign" gets its mechanism here: the sharing preset's `set` lists are the one place that says what a share hides; its UI stays parked (now 130: one declared list and a per-share override).

## Semantics
- **Order:** one engine task reads the bus in order. Per event: modes recomputed (manual, else `active_while` with hysteresis), `mode.start`/`mode.stop` emitted for changes, then rules matched in order (presets, then the user's, in file order); a rule's actions run in order in their own task, so a `wait = true` command or a `delay` blocks only that firing. Settings are resolved after each event and published only when they change.
- **Conflicts (recommended: priority):** a setting set by several active modes takes the value of the highest `priority`; equal priority → the mode defined later wins, and `rules check` warns when equal-priority modes set different values. Presets: sharing 100, locked 90, gaming 10, user modes 0 unless set. This is 020's "priority order between modes" (you narrowed it to priority or exceptions); no exceptions mechanism, so there is one rule to reason about. One-shot actions are not resolved: they apply in order, the last wins at the feature; `check` warns on two rules sending opposite actions (`media.pause`/`media.play`) on the same trigger.
- **Debounce:** noisy sources debounce in their feature, as today (sharing, game detection). Per rule `debounce_ms` (fire once the trigger has been quiet that long, with the last data) and `cooldown_ms` (at most once per window); per mode `start_after_ms`/`stop_after_ms`. Defaults 0; the presets keep today's timing.
- **Undo:** settings are state-based, nothing to undo. One-shots undo only where they say so: `on_stop` actions, or a `restore` the feature implements from its own snapshot (`media.pause { restore = true }` resumes only what it paused, as `pause_on_lock` does; `home.restore`, as `[react] off = "restore"`). Recommended over on/off action pairs: pairs drift when a mode starts twice or the daemon restarts in between.
- **Loops:** every engine-made event carries a `cause` chain (rule names). A rule never fires on an event whose chain already holds it; chains deeper than 4 are dropped with a warning; a rule firing more than 20 times in 10 s is paused until the next config reload, with a Notice. `rules check` reports static cycles (A's `mode.on X` → B on `mode.start X` → A's trigger).
- **Errors:** a bad rule or unknown kind is left out with a warning in `state.config_warnings` (094: lenient, never fatal). At run time a failing action is logged and shown as a Notice (at most once per rule per 10 min), and the firing goes on with its next action; the engine task never returns an error, so it never stops the daemon (125's `Task` contract).
- **Commands:** `run` spawns `program` directly (PATH lookup, no shell, stdin closed), env = the daemon's plus `env` plus `SPECTRA_RULE`, `SPECTRA_TRIGGER` and `SPECTRA_EVENT` (the trigger's data as JSON); killed with its process group at `timeout_ms`; stdout/stderr go to the log, cut at 4 KiB; exit ≠ 0 is an error as above.
- **Logging:** one line per firing (`rules: call-pauses-music on notification → media.pause`), one per mode change with its reason; the last 200 firings kept in memory for `explain`.

## Parsable: schema, CLI, settings view
- **Schema:** `spectra config schema` (107) includes `[modes]`, `[[rules]]` and `presets`; the trigger/condition/action/setting unions are built from the registry: per kind a `{ "<kind>": <params schema> }` object, all in a `oneOf`. Nix: `programs.spectra.settings.modes` / `.rules` from the same generator; where it can't type a union it falls back to `attrsOf anything` and `checkConfig` (the schema check at build time) catches mistakes.
- **CLI:** `spectra rules list [--json] [--kinds]` (resolved modes and rules with their source; `--kinds`: every registered trigger, condition, action and setting with its docs and schema); `spectra rules check [file]` (load, types, unknown kinds, conflicts, cycles; also run by `spectra config check`); `spectra rules explain [<mode>|<setting>|<rule>] [--json]` (live from the daemon: why a mode is on, which mode wins each setting, the last firings with cause chains and errors).
- **Settings view (later, read-only first):** a page in a future settings app: modes (label, icon, on now, why), rules in words through the `describe` templates, the winning value of each setting. It reads `rules list --json` and `explain --json` over the socket. Mockups first (letters), as always.

## Example (`config.toml`)
```toml
[reactions]
presets = ["gaming", "sharing", "locked"]     # the default; what they expand to:

# --- preset "gaming" ---
[modes.gaming]
label = "Gaming"
icon = "sports_esports"
priority = 10
active_while = "game.active"
set = { "stats.panel" = true, "idle.hold" = true }

# --- preset "sharing" ---
[modes.sharing]
label = "Sharing"
icon = "screen_share"
priority = 100
active_while = "sharing.active"
set = { "notifications.popups" = "hidden", "idle.hold" = true, "theme.hold" = true, "calendar.view" = "busy", "music.view" = "hidden", "vault.view" = "hidden" }

# --- preset "locked" ---
[modes.locked]
manual = false
priority = 90
active_while = "lock.locked"

# --- your own ---
[modes.meeting]
label = "Meeting"
icon = "groups"
priority = 50
active_while = { "focus.class" = ["zoom", "teams-for-linux"] }
stop_after_ms = 30000                         # alt-tabbing away doesn't end it
set = { "notifications.dnd" = true, "media.view" = "hidden", "idle.hold" = true }
on_start = [{ "media.pause" = { restore = true } }]
on_stop = [{ "home.restore" = {} }]

[[rules]]
name = "on-air-light"
on = { "mode.start" = "meeting" }
when = [{ time = { from = "08:00", to = "19:00" } }, { days = ["mon", "tue", "wed", "thu", "fri"] }]
then = [
  { "home.call" = { service = "light.turn_on", target = "light.on_air", data = { color_name = "red" } } },
  { run = { program = "obs-cmd", args = ["scene", "switch", "Camera"], env = { OBS_WS = "ws://localhost:4455" }, timeout_ms = 5000 } },
]

[[rules]]
name = "call-pauses-music"
on = { notification = { app = ["discord", "vesktop"], category = "call" } }
when = [{ not = { mode = "gaming" } }]
then = [{ "media.pause" = { restore = true } }]
debounce_ms = 500
```
Nix (home-manager): the same tree under `programs.spectra.settings`, e.g. `reactions.presets = [ "gaming" "sharing" "locked" ];`, `modes.meeting = { priority = 50; active_while."focus.class" = [ "zoom" ]; set."notifications.dnd" = true; };`, `rules = [ { name = "on-air-light"; on."mode.start" = "meeting"; then = [ { run = { program = "obs-cmd"; args = [ "scene" "switch" "Camera" ]; }; } ]; } ];`.
JSON (`spectra rules list --json`, abridged): `{"modes":{"meeting":{"source":"config","priority":50,"active_while":{"focus.class":["zoom","teams-for-linux"]},"set":{"notifications.dnd":true},…}},"rules":[{"name":"on-air-light","source":"config","on":{"mode.start":"meeting"},"then":[{"home.call":{…}},{"run":{"program":"obs-cmd",…}}]}]}`.

## Build plan (after 125)
1. **Open modes:** `ModeName`, `[modes.<name>]` with `active_while` (core conditions plus `game.active`, `sharing.active`, `lock.locked`), `manual`, the three presets; the modes feature reads them. Same state JSON (golden test), same tests.
2. **Settings:** `Registry::setting`, priority resolution, `Event::Settings`; each feature moves from `ModesChanged` + its mode keys to its resolved settings, one feature per commit, its old keys turned into sugar with a test (old config → same settings).
3. **Rules:** the engine crate, triggers/actions/conditions from the features, `run`, `notify`, loops/errors/logging; home `[react]` and media `pause_on_*` become sugar rules.
4. **CLI and schema:** `rules list|check|explain`, the registry unions in `config schema`, Nix options regenerated (`tools/nix-options/gen`), example config in `docs/examples`.
5. **Settings view:** mockups, then the read-only page.

**Built (branch `reactions`, 2026-11-25):**
- Phase 1: `Mode` keeps its three variants (so the state's order stays gaming, sharing, locked) plus `User(name)`; serde as the name, `[a-z][a-z0-9_-]*`. Core: `spectra_core::reactions` (`Registry` with `trigger`/`condition`/`action`/`setting`/`mode_set`, `NoParams`, `get`), `Feature::reactions()`, `Event::Settings`, `Event::Action`. `crates/rules` (`spectra-rules`): model (`Raw<T>` keeps entries as read, so one bad entry is a warning), compile (presets + config + registry, merge key by key, checks, notes for equal-priority conflicts), engine (pure state machine: hysteresis, priority/tie resolution, `mode.start`/`mode.stop`/`daemon.start`, debounce, cooldown, cause chain + depth 4, 20/10 s rate pause with a Notice, failures logged + a Notice at most once per rule per 10 min, `time`/`days` re-checked every 20 s), task (actions in their own task), `run` (no shell, own process group killed at the timeout, 4 KiB output to the log). `ModesFeature` is gone; `RulesFeature` runs in its place.
- Phase 2 (part): presets as embedded TOML; `game.active` (gaming), `sharing.active` (sharing), `lock.locked` (lock); settings `stats.panel` (stats reads it instead of `ModesChanged`) and `idle.hold` (`[idle] except_modes` turned into `mode_set` sugar with the source `config: idle.except_modes`). `crates/spectra/tests/reactions.rs` was written against the old modes feature first (gaming/sharing/locked by event and by hand, locked refusing requests, idle except modes) and passes unchanged on the engine. Not yet moved to settings: notifications, wallpaper, theme, media, weather, osd, music/calendar/vault/home clients (they read `ModesChanged` and their `modes` keys as before; those keys now accept user mode names).
- Phase 3: `[modes.<name>]` user modes, `spectra mode <name> on|off|auto` for any mode, `run`/`notify`/`delay`/`mode.*` actions. No feature triggers or actions yet (media.pause, home.call, focus.class, notification … next).
- Phase 4 (part): `spectra rules list [--json] [--kinds]`, `check [file]` (also in `spectra config check`), `explain [name] [--json]` (protocol `rules_explain` → `rules`). Nix options regenerated (`modes` is `attrsOf ModeDef`: the generator now reads `patternProperties`); the trigger/condition/action unions are still `anything` in Nix and a string-or-table in the schema (no per-kind `oneOf` yet).
- Decided here (inferred): kinds observe bus events (`Fn(params, &Event) -> Option<bool>` for conditions, `-> Option<data>` for triggers) instead of predicates over a state copy or `Event::Trigger`; user modes are defined in name order (BTreeMap); a manual setting, hysteresis and rate pauses reset on a config reload (as the old modes task did); `presets` naming an unknown preset is a warning; `[media|osd|weather.modes]` accept any valid mode name.

**Built, round 2 (branch `reactions`, 2026-11-25, after the user's test):**
- Privacy through the rules (above). Hidden helper modes (`hidden = true`: not in `state.modes`), presets of several modes, `state.settings` (every setting resolved; the shell reads `privacy.lock`, `privacy.notifications`, `privacy.wallpaper`, `privacy.vault` there through `Daemon.setting(key, fallback)`, the fallback being the old rule for an older daemon).
- Every feature off `ModesChanged`: notifications (`privacy.notifications`, action `notifications.dnd`), wallpaper (`wallpaper.image` from `[wallpaper.modes]`, `privacy.share_wallpaper`, `privacy.wallpaper`, action `wallpaper.set`), theme (`theme.hold`), media (`media.paused` from `pause_on_lock`, `media.hidden` from `[media.modes]`, actions `media.pause`/`media.play` through `state.media_request`), osd and weather (`*.hidden`), music/calendar clients (`privacy.music`/`privacy.calendar`), vault (`privacy.vault`, sent by the shell). Still on `ModesChanged`: idle's "already locked" check, the home client (it sends the mode list to the home service, whose `[react]` runs there; moving it needs `home.call`/`home.restore` actions in the home protocol) and the shell's mode chips.
- Kinds: `focus.class` (condition and trigger; crates/hyprland publishes `FocusChanged(class)` from `activewindow`, the title never leaves), `audio.capture` (condition and trigger; new crates/audio follows `pw-dump --monitor`, capture streams by app name), `sharing.held`.
- Soft names: an undefined mode in a condition, action or sugar is a note (`rules check` does not fail), a rule's `mode.on` of a missing mode or `wallpaper.set` of a missing picture is skipped with a notice and the error in `explain` (`Event::ActionFailed` from a feature).
- `spectra config schema` has the unions (`oneOf` of every kind with its params' schema); the Nix options keep `anything` for conditions, triggers and actions (inferred: a tagged union of recursive types has no clean option type, `t.oneOf` of submodules would accept the wrong branch), `checkConfig` checks them.
- docs/examples/meeting.nix (off unless imported; checked with home.nix in `nix flake check`).
- User rules outside Nix (you): `rules.d/*.toml` beside config.toml (`SPECTRA_RULES_DIR` overrides; Home Manager manages `~/.config/spectra` file by file, so the folder stays the user's), same format (`[modes.<name>]`, `[[rules]]`), watched with the config file (a saved file reloads the daemon's modules, as a config change does). Config and presets are locked, like accounts (106): a user file's mode or rule of a config name is a warning ("managed by config") and left out. `rules list`/`explain` show each one's source (`config`, `preset …`, `user: <path>`); `rules check` and `config check` read the folder beside the file they check.
- Follow-up (you, 2026-11-26): `spectra rules explain` lists under each mode what it sets, each value's source and whether it is in force now, and every rule with its file (it never showed the sets before; `list` is unchanged). `notifications.dnd` is a setting as well as an action, and the sharing preset's `privacy` mode holds it: do not disturb during a share, not only hidden content. The user's own switch (`spectra dnd`, the action) is the saved base; a mode only holds DND on over it, so after the share DND is exactly what it was before; switching DND during a share changes the base (kept after it) while the share still holds it on (inferred). Weakening it is a privacy warning like the `privacy.*` settings. The other new kinds have no sensible held state beyond what exists (`wallpaper.image`, `media.paused`; focus and audio capture are conditions).
- Next phase (you): schedules: time windows as a short condition (`time = "06:00-11:00"`, later sunrise/sunset) and values with randomness (`{ random = [...], every = "45m" }`). Kept open: `Cond` and `Action` are parsed from a value, so a string form of `time` is a new arm; a setting's value is any JSON and checked against its feature's type, so an object value (`random`) can be resolved by the engine before that check.
- Later (you): a rules editor in a settings app that shows config rules read-only and edits only the `rules.d` files.
- Changed (inferred): mode wallpapers now resolve by priority (locked 90 beats gaming 10 when both are on and both have one; before, gaming won), and a missing mode wallpaper falls through to the normal one, not to another mode's.

**Flaws:**
- More indirection: "why is DND on" now needs `explain`, not a grep.
- Setting keys are strings across features; a typo is a `check` warning, not a compile error. Nix typing of the unions is weaker than 107's other options.
- Today's keys plus the new form = two ways to say the same thing (kept so no config breaks).
- Privacy is config now (you): a user can drop the sharing preset or outrank it and show private things while sharing; the only guard is a loud warning (check, build-time checkConfig, state, explain), not a refusal. Trade-off taken for one mechanism instead of a hard-wired fast path; the timing is the same (the `privacy` mode follows ShareHold), one bus hop later.
- Soft names (you): a typo in a mode, picture or (later) set name is only a note at load and a notice when the rule fires, not a build error.
- `run` commands are as trusted as the config file (like Hyprland's exec); a slow `wait = true` command delays that rule's later actions.
- Locked as a mode is odd (not manual, follows the lock screen), kept so lock reactions use the same shape.

**Open:**
- Names: `active_while` vs `auto`, `set` vs `holds`, `[reactions]` vs top-level `presets`.
- Can a preset be removed entirely, or only overridden key by key (privacy)? Recommended: overridden per key; `presets = []` allowed with a `check` warning for sharing.
- Conditional settings (`set` per condition) or only through extra modes; recommended: modes only.
- Which triggers first beyond the presets (app focus, notification, monitor (dis)connect, idle, time of day, music play/pause); battery needs a power feature (UPower is only read for the lock today).
- Editing from the settings view: a Nix/TOML snippet to copy (recommended, declarative) or a state file like 120's choices, locked where config sets it.

# 184 Plugins: command modules first, then QML plugins in fixed slots
Status: done (merged 2026-12-22, accepted 2026-12-21); the three tiers superseded by one kind of plugin, a program, a look or both (2026-12-22, last section) · Source: a second user's asks (relayed by you, 2026-12-21) + you ("this all is ideal usecase for getting this project to be more modular (maybe plugins or whatever), our apps already extend the shell. maybe similar could any user add their own stuff?") + inferred (the tiers, slots, API, config and the picks below)

**Asks:** (a) "some more custom 'what clients are open on the current workspace', and only show the opened workspace" in the bar; (b) "a vpn thing where he can cycle through the different configs".

**Reopens 022** (rejected: "a versioned contract with no real consumers"): now there is a second user with needs the owner won't build. 023's "third parties can't extend without forking. Accepted." is amended for the bar, widgets and popouts; features stay modules.

**Decision (inferred):** three tiers, all declarative (config or Nix places them; no store, no downloads).
1. **Tier 1, command modules (v1, first):** Waybar's `custom` modules, drawn by Spectra. The daemon runs `exec`, either `interval = <s>` (one line per run) or `mode = "stream"` (one JSON line per change); each line `{text, icon, tooltip, state}` (`state`: `on`, `off`, `busy`, `warn`, `error`; Waybar's `alt`, `class`, `percentage` accepted, so Waybar scripts work). `on_click`, `on_right_click`, `on_middle_click`, `on_scroll_up`, `on_scroll_down` run commands; `menu` (a command printing rows `{label, sub, icon, checked, exec}`) gives a popout. Plain text lines count as `{text}`. `private = true` hides the text while sharing. Covers (b).
2. **Tier 2, QML plugins (v1.1, next):** a folder with `plugin.toml` (`name`, `version`, `api = 1`, `slots = ["bar", "popout"]`) and one QML file per slot, loaded from `~/.config/spectra/plugins/<name>/` or a Nix store path. Fixed slots, version 1: **bar item**, **popout** (from its bar item), **desktop widget** (056's placement); later, same API: **settings page** (read-only facts), **launcher source** (a prefix and rows).
3. **Tier 3, process plugins (later):** a service with its own socket and `hello` + `version`, the way the apps plug in (`*-core` + QML packages). For heavy ones; not designed now.

**(a) is built in, not a plugin:** the workspace pill already shows each workspace's window symbols; add `[bar.workspaces] only = "active"`, `windows = "symbols" | "icons" | "none"`, `focused`, `max_windows` (mockup PW1–PW3). The same piece doubles as the sample QML plugin in the gallery.

**API v1 (`Spectra` singleton, read-only data plus a few calls):**
- `workspaces` (id, name, monitor, active, special) and `windows` (id, app class, workspace, focused, floating, fullscreen): **never titles** (009).
- `modes`, `sharing` (on, and the `[privacy.share] hide` list), `monitor` (this instance's monitor), `config` (the plugin's own `[plugins.<name>]` table).
- `Theme` roles and `Look`'s scale (sizes, spacing, type, motion); the kit's blocks (StyledText, rows, IconButton, BarPopout's body) as the only visual parts.
- `run(argv)` → exit code + stdout; `stream(argv)` → lines; `openPopout()`; `log(text)`. Commands run through the daemon (its scope, its timeouts, its log), not QML's `Process`.

**Config:**
```toml
[bar]
entries = ["workspaces", "custom:vpn", "spacer", "plugin:ws-windows", "status", "clock"]

[[bar.custom]]
name = "vpn"
exec = "vpn-ctl status --json --follow"
mode = "stream"                  # or: interval = 5
on_click = "vpn-ctl next"
on_right_click = "vpn-ctl down"
on_scroll_up = "vpn-ctl prev"
on_scroll_down = "vpn-ctl next"
menu = "vpn-ctl list --json"
private = true

[plugins.ws-windows]             # handed to the plugin as Spectra.config
max = 5
```
```nix
programs.spectra.plugins.ws-windows = { src = ./plugins/ws-windows; settings.max = 5; };
programs.spectra.shell.settings.bar.custom = [{ name = "vpn"; exec = "${vpnCtl}/bin/vpn-ctl status --json --follow"; mode = "stream"; }];
```
A plugin placed nowhere is loaded but shown as "Off" in Settings; a `plugin:`/`custom:` entry without a definition is left out (as unknown entries today) and listed as an error.

**Versioning:** `api = 1` is a major; additions inside a major are allowed and a plugin may ask for `api = "1.2"`. The shell loads a plugin whose major it supports and whose minor it has; otherwise "Not loaded: needs api 2". On a major bump the old one stays for one minor shell release. The command line format is versioned the same way (`{"version":1}` optional first line). Built-in apps keep their own socket `hello` versions.

**Security and privacy:** QML plugins run inside the shell with its rights: only what the user installs. The privacy rules hold by API for tier 1 and 3 (they get no titles at all). For tier 2 the loader refuses a plugin importing `Quickshell.Hyprland`, `Quickshell.Services.Mpris`, `Quickshell.Services.Notifications` or `Quickshell.Io` (the kit's spectra-lint import rule, run at load and as a Nix build check), and the docs say plainly: a guardrail against accidents, not a sandbox.

**Errors (PE1 recommended):** a bad line is skipped and the entry keeps its last good value, dimmed, with a small dot and the reason in the tooltip; a crash restarts with backoff (1, 5, 10, 30 s, then every minute, 5 tries) then stops; no notifications. A QML plugin that fails to load keeps a placeholder glyph in its slot. One log per plugin in `$XDG_STATE_HOME/spectra/plugins/<name>.log`; `spectra plugin list | restart <name>`.

**Settings › Plugins:** a read-only page (new "System" group in 178's rail): each plugin's kind, source, api, slots, status and why; Restart and Open log are the only actions. The built-in apps listed as first-party.

**Built-in apps:** first-party plugins in spirit; they move onto the slot API **later** (long term yes: one way in; not now: their deeper hooks, the lock, the dock, sharing rules, have no slots yet).

**Gallery and tests:** a `Plugins` gallery page with a fake plugin folder (a tier-2 bar item, popout and widget) and a fake command module fed fixed lines (on, busy, off, bad JSON, crashed), rendered in all three styles; Rust tests for the line parser (Waybar keys, plain text, bad JSON, version line), the backoff and the action commands; a lint test that the refused imports are refused; the shell-load check with one plugin of each tier.

**Others:** Waybar: tier 1 copies its `custom` module (format and click keys) but Spectra draws it. Caelestia: no plugin API; extending means forking its QML. AGS: everything is user code (JS/TS widgets on GTK), the most open and the least consistent, the opposite end from Spectra's fixed slots.

**Mockups (Plugins):** VPN entry PG1 glyph only, PG2 glyph + short label, PG3 PG2 + a popout from `menu` (recommended); windows PW1 symbols, PW2 symbols with the focused one on a plate (recommended), PW3 the apps' own icons; errors PE1 (recommended), PE2 silent; the Settings page.

**Flaws:**
- A public API is the contract 022 feared: every rename in Theme, Look or the kit blocks now needs care or an api bump.
- A vertical 48 px bar fits about four characters: tier 1 text must be short (`alt`), so many Waybar scripts look cramped.
- The import guardrail is easy to get around (`Qt.createQmlObject` with a string); a QML plugin can still freeze or crash the whole shell.
- Commands run as the user: a `custom` entry in a shared config runs whatever it says (same as Hyprland's `exec`).
- Tier 1 adds a long-lived process per streaming module (wakeups count against 146's budget).

**Open:**
- Your go on reopening 022, and the order (tier 1, (a) built in, then tier 2).
- PG, PW and PE picks.
- Tier 2's slot list for v1: bar item, popout and widget only, or also the settings page and launcher source.
- Whether the kit blocks are part of the API (more consistent plugins, a bigger contract) or only Theme and Look.
- Lint refusal vs a documented risk for `Quickshell.Hyprland` (recommended: refuse, with an `unsafe_imports = true` escape per plugin in config).
- Whether command modules may also be desktop widgets (a text card) in v1.

**Your answers (you, 2026-12-21; the acceptance):**
- Your go: 022 reopened; order tier 1, then tier 2 and tier 3, **both in v1**.
- **PG3** (glyph + short label, the `menu` popout) and **PW1** (symbols in the primary pill, the focused one filled).
- **PE2**, "but with a more clear plugin isn't working anymore somewhere": a failed command module hides from the bar (no dot, no dimmed value); the failure shows elsewhere: Settings › Plugins (status and reason, the last log lines, Restart and Open log), **one** desktop notification when a plugin stops for good (after its restarts back off), with an "Open log" action, never one per failure; and a red dot on the Plugins row of the Settings rail (the launcher's Settings row has no state; no control centre exists). Supersedes "Errors (PE1 recommended)" and "no notifications" above.
- **Tier 3 moves into v1** ("plugins with their own program are kinda important"): a process plugin is a service with its own socket that speaks a `hello` with `version`, like the apps; it registers in the same registry and health model as tier 1.

**Open answered (inferred, the recommendations):**
- Tier 2's slots in v1: bar item, popout, desktop widget; the settings page and launcher source later.
- The kit's QML blocks are **not** part of the API yet: only Theme's roles and Look's scale.
- `Quickshell.Hyprland`, `Quickshell.Services.Mpris`, `Quickshell.Services.Notifications` and `Quickshell.Io` are refused by the lint, with `unsafe_imports = true` per plugin (`[plugins.<name>]`) as the escape.
- Command modules as desktop widgets: later.
- `[plugins.<name>]` (inferred): the plugin's own table is `settings` (`[plugins.ws-windows.settings] max = 5`, as the Nix shape's `settings.max`), beside `src`, `enable` and `unsafe_imports`; the top-level keys stay the loader's.
- Restarts (inferred): 1, 5, 10, 30, 60 s, then it stops (5 tries); a run of 60 s without a crash (a stream) or a good run (an interval) starts the count again.

**Tier 3 as built (inferred, 2026-12-21; docs/plugins/protocol.md):**
- **stdio, not a socket:** JSON lines on the program's stdin and stdout, the daemon starts it (no shell) in its own process group. Supersedes "a service with its own socket" above: the daemon owns its life (backoff, stop, its group killed with it), no socket path to agree on, nobody else can pose as it, any language works. Flaw: it can't outlive a daemon restart (it gets `welcome` again).
- **api 1.0:** `hello {name, version, api}` within 10 s, `welcome {api, settings, sharing}`; from the plugin `state`, `menu` (rows with `id`s), `notify`, `log`, `health`; to it `click {button}`, `scroll {direction}`, `open`, `pick {id}`, `sharing {on}`, `settings` (reserved), `stop`. Unknown types and fields ignored both ways. Theme roles are not sent (a bar value needs none).
- **Naming:** `plugin:<name>` places any `[plugins.<name>]` (tier 2 or 3), `custom:<name>` a `[[bar.custom]]`; a process plugin draws with the same PG3 entry and popout.
- **Config:** `[plugins.<name>] exec`, `args`, `env`, `on_demand`, or the folder's `plugin.toml` `kind = "process"` + `[process]`. `on_demand = true`: runs only while an entry places it; without it, it runs while enabled, placed or not (a plugin that only notifies).
- **Notifications:** titled `<name>: <summary>`, 3 a minute per plugin, more dropped to the log.
- **Exit:** the daemon now waits (2 s at most) for its modules at exit and the plugins feature kills every process group still running, so no plugin (or command module) outlives the daemon.
- **Helper:** an sh library (`docs/examples/spectra-plugin.sh`) and the VPN example; a Rust crate for plugin authors would go in the kit repo later, not now.

**(a) as built (inferred, 2026-12-21; PW1):** `[bar.workspaces] only = "all" | "active"` (active: only the bar's monitor's shown workspace), `windows = true | false` and `focused = true | false` are **booleans**, not the `windows = "symbols" | "icons" | "none"` above (the apps' own icons, PW3, were not picked); `max_windows` caps the symbols, the rest as "+N" (0: no cap). `focused` (only the focused window's symbol filled, the others outlined) applies **only with `only = "active"`**; the all view stays as before (every symbol filled).

**Tier 2 as built (inferred, 2026-12-21; docs/plugins/qml.md):** folders found in `~/.config/spectra/plugins/<name>/` or named by `[plugins.<name>] src`; `plugin.toml` with `kind = "qml"` and `[slots]` (bar, popout, widget); the plugin reads its settings as `plugin.settings` (not `Spectra.config` above); a widget needs `[plugins.<name>.widget]`. The daemon checks the folder (api, slot files, the import lint; `spectra plugin check` offline, run by the Nix module on every `src`); the shell loads the slots and reports each load, a failure stops it with the one notice.

**Tiers 2 and 3 together (inferred, 2026-12-21):** the daemon gives every `[plugins.<name>]` to tier 3 first (config `exec`, or `plugin.toml` `kind = "process"`), the rest to tier 2; the bar draws `plugin:<name>` by the plugin's kind (a process plugin as PG3's entry, a QML one in its bar slot). Restart re-reads a plugin that isn't running, whatever its kind; Restart and Open log show for every kind in Settings.

**One kind of plugin (you, 2026-12-22; supersedes the three tiers and kinds above as a user-facing concept):** "I don't like the separation into these 3 categories, it's just very weird." And: "we're missing a program with qml". Accepted model:
- A plugin is a folder with `plugin.toml` (`name`, `version`, `api`, `description`), placed as `plugin:<name>` (bar) and/or `[plugins.<name>.widget]`, configured in `[plugins.<name>]`; health, logs and restart the same for all.
- Two optional parts, at least one: **`[program]`** (it gives the data: the bar value, popout rows and picks, notifications, health, log) and **`[look]`** (`bar`, `popout`, `widget` QML files). Without a look Spectra draws the entry and popout from the program's data (PG3); with one the look draws them.
- `[program]` has the fields of `[[bar.custom]]` (one type, `CustomModule`): `exec`, `mode` = `interval` (run every N s, read its line; what command modules did) | `running` (kept running, JSON lines both ways; what process plugins did) | `stream` (inferred: kept for Waybar's continuous scripts, every line a value, no messages), `interval`, the click commands and `menu` (not with `running`: it gets those as messages), `icon`, `private`, `env`, `on_demand`.
- The look reads its program: `plugin.value` (the latest value), `plugin.data` (the value's `data`: anything, `onDataChanged` per change), `plugin.running`, and `plugin.send(data)` (inferred design). A running program gets `{"type":"message","data"}`; an interval one runs at once with `SPECTRA_MESSAGE`. Plugin api 1.1 (QML and protocol: `data` in `state` and lines, `message`).
- `[[bar.custom]]` stays: a small plugin defined in config.toml with the program's fields; `plugin:<name>` places it as well as `custom:<name>` (inferred).

**As built (inferred, 2026-12-22):**
- `kind`, `[slots]` and `[process]` are refused with a hint ("[program] and [look] replace kind, [slots] and [process]"), not accepted with a deprecation: nobody has published a plugin.
- **Every `exec` is a shell line** (`sh -c`), run in the plugin's folder, in every mode (a running program was argv without a shell before): one rule for `[program]`, `[[bar.custom]]` and `[plugins.<name>] exec`; `args` are appended quoted. Every command gets `SPECTRA_SETTINGS` (the settings as JSON), so an interval program reads its settings too.
- With a program and a look the program's health is the plugin's; a look that fails to load stops the program and holds the plugin Stopped until a restart.
- The bar draws `plugin:<name>` with the look's bar slot when it has one, else the program's value. `state.plugins.list[]` has `program` (its mode) and `look` instead of `kind`.
- Nix: `programs.spectra.plugins.<name>.package` is now a package whose output is the plugin's folder (as `src`), not a program; every example in the examples repo is packaged that way.
- Examples (spectra-org/plugins): `git-repos` (program, interval), `vpn-switch` (program, running), `world-clock` (look), `disk-usage` (both: a running Python program reading `df`, a ring and a bar per disk drawn by its look; a click asks the program to open the disk). The guide's smallest: `free-space` (a program, one file), `window-count` (a look), `counter` (both).

**Flaws (2026-12-22):** three program modes are still three things to explain (`stream` only for Waybar scripts); `[[bar.custom]]` takes `on_demand` and `env`, which matter little there; a look reading `data` must mind privacy itself (`private` hides only Spectra's own drawing); a shell line for a running program means quoting paths with spaces.
**Open (2026-12-22):** drop `stream` once a running program may print plain values without `hello`; a Rust/Python helper library for programs; settings changes without a restart (`settings` message).

**Places, 2026-12-22 (you: "yes queue them, mockups first"):** launcher commands, a plugin window and a settings section, proposed in [185](185-plugin-places.md); they take the place of the "settings page" and "launcher source" slots above.

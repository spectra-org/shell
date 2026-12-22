# 185 Plugin places: launcher commands, a plugin window, a settings section
Status: done (merged 2026-12-22; accepted 2026-12-22: PX3, PY1, PZ1, PT1) · Source: you (the three places, 2026-12-22: "yes queue them, mockups first"; the picks and "small questions: your answers right") + inferred (the shapes and names)

**Follows 184** (one kind of plugin: a folder with `plugin.toml`, a `[program]`, a `[look]` or both). 184 parked "the settings page and launcher slots" as later; you asked for them now, plus a window.

**Decision (inferred, to pick):**
1. **Launcher commands.** A plugin lists actions: fixed in `plugin.toml` (`[[commands]]`: `id`, `name`, `description`, `icon`, `keywords`, and exactly one of `send = {…}` a message to the program, `exec` a shell line in the folder, `open = "window" | "popout"`, `rows` a pick list from the program's menu rows) or sent by a running program (`{"type":"commands","commands":[…]}`, replacing its earlier list; a pick comes back as `{"type":"command","id"}`; protocol 1.2). Each action is also a Hyprland global `spectra:plugin:<name>:<id>` and `spectra plugin run <name> <id>`. Where they show:
   - **PX1** mixed with the apps, the plugin's name in the second line (capped at 3 per plugin per search).
   - **PX2** a section per plugin under the apps, headed by its glyph and name.
   - **PX3** only in the commands mode `>` beside the built-ins, a chip with the plugin's name; a quiet "3 commands match · type >con or Tab" line in the apps search. **Recommended:** it is what you picked for commands (095 LX1), the apps search stays apps, and commands already rank, show state and keybinds.
   - Every variant: a `…` command opens a pick list in the launcher (a chip in the field, typing filters, Esc back), the rows the same as the popout's `menu` rows.
2. **A plugin window**, a new look part `[look] window = "Window.qml"` (`[window] title, icon, size`): the plugin draws the body, Spectra the frame (PanelFrame's header: glyph, title, the plugin's name, refresh/close). Opened from a command (`open = "window"`), the reserved keybind `spectra:plugin:<name>:window`, or `plugin.openWindow()` from its popout; reads `plugin.data`, sends `plugin.send()`; the program gets `{"type":"window","open"}`.
   - **PY1** an ordinary app window (AppWindow, like Settings and Files: float or tile, `memory`, Alt-Tab, rules; `[plugins.<name>.window] mode, size`). **Recommended:** behaves like every other window, a long-lived tool can sit beside the work, no new surface type.
   - **PY2** a large centred overlay sheet (1040 × 680) over a dim scrim, Esc closes, keyboard grabbed.
   - **PY3** a 480 px drawer joined to the right screen edge (the Home drawer's shape).
   - (Labels renamed on acceptance: see the mapping below.)
3. **A settings section.** `plugin.toml` declares `[settings.<key>]`: `type` (`bool`, `number` with `min`, `max`, `unit`, `integer`; `string` with `max_length`, `pattern`; `choice` with `choices`; `list` of strings or of tables with `fields`), `default`, `description`. Spectra fills in defaults (the program's `welcome`, `SPECTRA_SETTINGS` and the look's `plugin.settings` get every declared key), checks values at load and in `spectra plugin check` (so a Nix config fails the build), generates typed Nix options and `spectra plugin docs <name>`, and draws the rows in Settings › Plugins: read-only like 178's config rows (a lock, the value as its control, the key, Copy). A bad value shows red with the reason; the plugin gets the default. Optionally `[look] settings = "Settings.qml"`, its own page under the rows (read-only too). Layout:
   - **PZ1** a plugin list and a detail beside it, in the Plugins page.
   - **PZ2** today's cards; a card opens to its health line and rows.
   - **PZ3** a sub-page per plugin: rail rows under Plugins, each plugin's own page (crumb back, header, health with Restart and Open log, the rows at full width, where it is placed, its own page last); Plugins stays the overview. **Recommended:** room for every row type and an own page, search lands on the row, the page shape of Wi-Fi or Displays.
   - Editing: **PT1** read-only (**recommended**: "declarative, not WYSIWYG", the same rule as every config row) or **PT2** a `live = true` key editable in Settings as runtime state (`$XDG_STATE_HOME/spectra/plugins/<name>/settings.json`, over the config value until Reset, the program told by a `settings` message), like Wi-Fi's switch or 182's display layout.

**Mockups:** `docs/designs/mockups/PluginLauncher.dc.html` (PX), `PluginWindow.dc.html` (PY), `PluginSettings.dc.html` (PZ, PT), each with its `plugin.toml` proposal board.

**Flaws:**
- Three more contracts in the plugin API (`[[commands]]`, `[look] window`, `[settings]`), each needing care or an api bump later.
- PX3 hides plugin commands behind `>`: the hint line is the only discovery from the apps search.
- A program's commands only have a keybind while the program has announced them; a bind pressed before that is logged and dropped.
- PY1: Quickshell has one app id per process, so every plugin window is class `spectra`, told apart by its title only; window rules by title are brittle.
- A plugin window is a whole QML surface in the shell's process: a heavy one slows the shell (184's "a guardrail, not a sandbox").
- The schema doubles what a plugin may already check itself; `plugin.toml` `[settings.<key>]` (the schema) and config's `[plugins.<name>.settings]` (the values) read alike.
- PT2 would be the first config-like value set by clicking; two sources for one key (config and state) need the "changed here" mark to stay honest.

**Open (yours):**
- PX1, PX2 or PX3; PY1, PY2 or PY3 (one frame for all, or a `[window] frame` hint the plugin may set and you may override); PZ1, PZ2 or PZ3; PT1 or PT2.
- Keybind naming: `spectra:plugin:<name>:<id>` (inferred; Hyprland splits app id and name at the first `:`, the rest stays the name) or a flatter `spectra:<name>-<id>`.
- Window lifetime (inferred: made on first open, hidden on close, destroyed on a plugin restart), and whether a plugin may have more than one window.
- A program's commands with a `state` (the "on" chip): keep, or only fixed commands get state from the program's value.
- Whether undeclared settings keys are an error or passed on with "not declared" (inferred: passed on, listed).
- Order of building: settings schema first (it helps every plugin), then commands, then the window (inferred).

**Accepted (you, 2026-12-22):** PX3, PY1, PZ1 and PT1; "small questions: your answers right", so:
- **PT1:** settings rows in Settings are read-only, from config (declarative); no `live` key.
- **Frame:** Spectra decides the window frame; a plugin can't hint one (no `[window] frame`).
- **Keybind:** `spectra:plugin:<name>:<id>`; the window's own `spectra:plugin:<name>:window`.
- **Window lifetime:** made on the first open, hidden on close, one per plugin, destroyed on a plugin restart.
- **Undeclared settings keys:** passed on, listed "not declared" in Settings, a warning in `spectra plugin check`; otherwise ignored.
- **Order:** the settings schema first, then commands, then the window.

**Labels renamed on acceptance** (PL, PW, PS and ED were taken: 184's PW1 workspace symbols, FilesApp2's PL1–3, PS and ED on other boards): PL1–3 → **PX1–3**, PW1–3 → **PY1–3**, PS1–3 → **PZ1–3**, ED1–2 → **PT1–2**. The mockups, canvas.json and the designs README use the new ones.

**Built (2026-12-22, branch plugins-all; inferred where not above):**
- Settings: `[settings.<key>]` with bool, number, string, choice, list (`fields` for tables); a field or key with a `default` may be left out. A refused value: the plugin gets the default and runs with a warning (not stopped); the Nix switch fails through `spectra plugin check --settings`. **Typed Nix options from the schema: not done** (the module checks the values at build time instead).
- PZ1: the plugin's own `Settings.qml` (`[look] settings`) loads below the generated rows.
- PX3: plugin commands are ranked together with Spectra's own (a plugin's "Connect" before a built-in whose description merely contains "con"); an empty `>` shows at most 3 per plugin. Tab moves the apps search into `>` only while the hint line shows (else Tab still moves the selection). The pick list puts the command's glyph and name in the field's placeholder (no separate chip). No `[launcher] plugin_hint` switch yet.
- Commands also run from `spectra plugin run <name> <id>`; the daemon asks the shell (`state.plugins.ask`) for what only the shell can open (window, popout, pick list).
- A popout opened by a command or keybind opens on the focused screen's bar entry; without a bar entry there nothing opens.

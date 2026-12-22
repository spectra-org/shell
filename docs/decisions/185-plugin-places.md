# 185 Plugin places: launcher commands, a plugin window, a settings section
Status: proposed (mockups PL, PW, PS, ED; nothing built) · Source: you (the three places, 2026-12-22: "yes queue them, mockups first") + inferred (the shapes, names and picks below)

**Follows 184** (one kind of plugin: a folder with `plugin.toml`, a `[program]`, a `[look]` or both). 184 parked "the settings page and launcher slots" as later; you asked for them now, plus a window.

**Decision (inferred, to pick):**
1. **Launcher commands.** A plugin lists actions: fixed in `plugin.toml` (`[[commands]]`: `id`, `name`, `description`, `icon`, `keywords`, and exactly one of `send = {…}` a message to the program, `exec` a shell line in the folder, `open = "window" | "popout"`, `rows` a pick list from the program's menu rows) or sent by a running program (`{"type":"commands","commands":[…]}`, replacing its earlier list; a pick comes back as `{"type":"command","id"}`; protocol 1.2). Each action is also a Hyprland global `spectra:plugin:<name>:<id>` and `spectra plugin run <name> <id>`. Where they show:
   - **PL1** mixed with the apps, the plugin's name in the second line (capped at 3 per plugin per search).
   - **PL2** a section per plugin under the apps, headed by its glyph and name.
   - **PL3** only in the commands mode `>` beside the built-ins, a chip with the plugin's name; a quiet "3 commands match · type >con or Tab" line in the apps search. **Recommended:** it is what you picked for commands (095 LX1), the apps search stays apps, and commands already rank, show state and keybinds.
   - Every variant: a `…` command opens a pick list in the launcher (a chip in the field, typing filters, Esc back), the rows the same as the popout's `menu` rows.
2. **A plugin window**, a new look part `[look] window = "Window.qml"` (`[window] title, icon, size`): the plugin draws the body, Spectra the frame (PanelFrame's header: glyph, title, the plugin's name, refresh/close). Opened from a command (`open = "window"`), the reserved keybind `spectra:plugin:<name>:window`, or `plugin.openWindow()` from its popout; reads `plugin.data`, sends `plugin.send()`; the program gets `{"type":"window","open"}`.
   - **PW1** an ordinary app window (AppWindow, like Settings and Files: float or tile, `memory`, Alt-Tab, rules; `[plugins.<name>.window] mode, size`). **Recommended:** behaves like every other window, a long-lived tool can sit beside the work, no new surface type.
   - **PW2** a large centred overlay sheet (1040 × 680) over a dim scrim, Esc closes, keyboard grabbed.
   - **PW3** a 480 px drawer joined to the right screen edge (the Home drawer's shape).
   - (Not 184's PW, the workspace symbols; same letters, another board.)
3. **A settings section.** `plugin.toml` declares `[settings.<key>]`: `type` (`bool`, `number` with `min`, `max`, `unit`, `integer`; `string` with `max_length`, `pattern`; `choice` with `choices`; `list` of strings or of tables with `fields`), `default`, `description`. Spectra fills in defaults (the program's `welcome`, `SPECTRA_SETTINGS` and the look's `plugin.settings` get every declared key), checks values at load and in `spectra plugin check` (so a Nix config fails the build), generates typed Nix options and `spectra plugin docs <name>`, and draws the rows in Settings › Plugins: read-only like 178's config rows (a lock, the value as its control, the key, Copy). A bad value shows red with the reason; the plugin gets the default. Optionally `[look] settings = "Settings.qml"`, its own page under the rows (read-only too). Layout:
   - **PS1** a plugin list and a detail beside it, in the Plugins page.
   - **PS2** today's cards; a card opens to its health line and rows.
   - **PS3** a sub-page per plugin: rail rows under Plugins, each plugin's own page (crumb back, header, health with Restart and Open log, the rows at full width, where it is placed, its own page last); Plugins stays the overview. **Recommended:** room for every row type and an own page, search lands on the row, the page shape of Wi-Fi or Displays.
   - Editing: **ED1** read-only (**recommended**: "declarative, not WYSIWYG", the same rule as every config row) or **ED2** a `live = true` key editable in Settings as runtime state (`$XDG_STATE_HOME/spectra/plugins/<name>/settings.json`, over the config value until Reset, the program told by a `settings` message), like Wi-Fi's switch or 182's display layout.

**Mockups:** `docs/designs/mockups/PluginLauncher.dc.html` (PL), `PluginWindow.dc.html` (PW), `PluginSettings.dc.html` (PS, ED), each with its `plugin.toml` proposal board.

**Flaws:**
- Three more contracts in the plugin API (`[[commands]]`, `[look] window`, `[settings]`), each needing care or an api bump later.
- PL3 hides plugin commands behind `>`: the hint line is the only discovery from the apps search.
- A program's commands only have a keybind while the program has announced them; a bind pressed before that is logged and dropped.
- PW1: Quickshell has one app id per process, so every plugin window is class `spectra`, told apart by its title only; window rules by title are brittle.
- A plugin window is a whole QML surface in the shell's process: a heavy one slows the shell (184's "a guardrail, not a sandbox").
- The schema doubles what a plugin may already check itself; `plugin.toml` `[settings.<key>]` (the schema) and config's `[plugins.<name>.settings]` (the values) read alike.
- ED2 would be the first config-like value set by clicking; two sources for one key (config and state) need the "changed here" mark to stay honest.

**Open (yours):**
- PL1, PL2 or PL3; PW1, PW2 or PW3 (one frame for all, or a `[window] frame` hint the plugin may set and you may override); PS1, PS2 or PS3; ED1 or ED2.
- Keybind naming: `spectra:plugin:<name>:<id>` (inferred; Hyprland splits app id and name at the first `:`, the rest stays the name) or a flatter `spectra:<name>-<id>`.
- Window lifetime (inferred: made on first open, hidden on close, destroyed on a plugin restart), and whether a plugin may have more than one window.
- A program's commands with a `state` (the "on" chip): keep, or only fixed commands get state from the program's value.
- Whether undeclared settings keys are an error or passed on with "not declared" (inferred: passed on, listed).
- Order of building: settings schema first (it helps every plugin), then commands, then the window (inferred).

# Settings, launcher commands and a window (api 1.2)

Three more places a plugin can use, all declared in `plugin.toml` (decision 185). Set `api = "1.2"`.

## Declared settings: `[settings.<key>]`
```toml
[settings.interval]
type = "number"          # bool | number | string | choice | list
default = 60
min = 5
max = 3600
integer = true
unit = " s"
description = "How often the disks are read"

[settings.zones]         # a list of tables: `fields`
type = "list"
default = [{ label = "Tokyo", short = "TYO", tz = "Asia/Tokyo" }]
[settings.zones.fields.label]
type = "string"
[settings.zones.fields.short]
type = "string"
max_length = 4
default = ""             # a field with a default may be left out
[settings.zones.fields.tz]
type = "string"
```
- Per type: `number` takes `min`, `max`, `unit`, `integer`; `string` `max_length`; `choice` `choices = ["a", "b"]`; `list` `fields` (its items are tables) or nothing (any values).
- The user's `[plugins.<name>.settings]` is checked against them: a missing key gets its `default`; a refused value gets the default too, the plugin runs with a warning ("settings: zones is refused, its default is used") and the Nix switch fails (`spectra plugin check --settings`). A key you don't declare is passed on as it is, with a warning in the check.
- Settings › Plugins shows each one read-only (a switch, a slider with its range, the choices, a chip per list item, the value), with Copy for the option's name. An own page below them: `[look] settings = "Settings.qml"` (a slot like the others).
- Without `[settings]` nothing is checked (api 1 and 1.1 plugins).

## Launcher commands: `[[commands]]`
```toml
[[commands]]
id = "open"                    # lowercase letters, digits, -
name = "Open disk usage"
description = "Disks and their largest folders"
icon = "donut_large"
keywords = ["df", "du"]
open = "window"                # exactly one of the four:
# send = { disconnect = true } # a message to the program (as plugin.send)
# exec = "./tool now"          # a shell line in the plugin's folder
# rows = true                  # a pick list: the program's menu rows ("./tool rows": another line's)
```
- They show in the launcher's commands mode (`>`) beside Spectra's own, a chip naming the plugin; the apps search says "3 commands match · type >con or Tab". A `rows` command lists the rows in the launcher (typing filters, Enter picks as the popout does, Esc goes back).
- A running program can add its own: `{"type":"commands","commands":[{id, name, description, icon, keywords, state}]}` (each replaces the last; `state`: `on`, `busy`); a pick comes back as `{"type":"command","id":…}`.
- Each is a keybind: `hl.bind("SUPER + D", hl.dsp.global("spectra:plugin:disk-usage:open"))`; by hand: `spectra plugin run <name> <id>`. A command only counts while its plugin runs (an announced one once announced; before that the keybind is logged and dropped).

## A window: `[look] window`
```toml
[look]
window = "Window.qml"
[window]
title = "Disk usage"     # default: the plugin's name
icon = "donut_large"
size = [1000, 660]       # at least 480 × 360
```
- An ordinary app window (like Settings: it floats or tiles, Alt-Tab, window rules by its title); Spectra draws its header, `Window.qml` the rest, with the same `plugin` object (`plugin.data`, `plugin.send`).
- It opens from a command (`open = "window"`), the keybind `spectra:plugin:<name>:window`, or `plugin.openWindow()` (`plugin.closeWindow()`, `plugin.windowOpen`). It is made on the first open, hidden on close, made anew when the plugin restarts.
- A running program hears `{"type":"window","open":true|false}`.
- The user's say: `[plugins.<name>.window] mode = "float" | "tile"`, `size = [w, h]`.

Example: [disk-usage](https://github.com/spectra-org/plugins/tree/master/disk-usage) (a window and a command), [vpn-switch](https://github.com/spectra-org/plugins/tree/master/vpn-switch) (announced commands), [world-clock](https://github.com/spectra-org/plugins/tree/master/world-clock) (a list of tables), [git-repos](https://github.com/spectra-org/plugins/tree/master/git-repos) (a pick list).

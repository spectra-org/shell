# A plugin's look

A plugin's look is its QML files, which Spectra loads into the bar, a bar popout or a desktop widget. It runs inside the shell, so it looks like the rest of the shell and costs no extra process. A plugin with a [program](program.md) too reads that program's data and sends it messages (below). Overview: [README.md](README.md).

## In five steps
A plugin that shows how many windows are open, and lists them in its popout.

1. **A folder** `~/.config/spectra/plugins/window-count/` (a folder there is found without config) with `plugin.toml`:
   ```toml
   name = "window-count"     # the folder's name: lowercase letters, digits, -
   version = "0.1.0"
   api = "1"                 # the API it was written for

   [look]                    # the file of each slot it fills
   bar = "Bar.qml"
   popout = "Popout.qml"
   ```
2. **The bar slot**, `Bar.qml`. The root declares `property var plugin`; `Spectra` is the data and the look:
   ```qml
   import QtQuick
   import Spectra

   // How many windows are open, in a pill; a click opens the popout.
   Rectangle {
       id: root

       property var plugin

       implicitWidth: Spectra.look.barPillWidth
       implicitHeight: Spectra.look.control.sm
       radius: width / 2
       color: Spectra.theme.surfaceContainerHigh

       Text {
           anchors.centerIn: parent
           text: Spectra.windows.length
           color: Spectra.theme.primary
           font.pixelSize: Spectra.look.type.title.size
           font.family: Spectra.look.fontFamily
       }

       MouseArea {
           anchors.fill: parent
           onClicked: root.plugin.openPopout()
       }
   }
   ```
3. **The popout**, `Popout.qml`: the windows' classes, and a command's output through `plugin.run` (commands run in the daemon; their errors land in the plugin's log):
   ```qml
   import QtQuick
   import Spectra

   Column {
       id: root

       property var plugin
       property string kernel: ""

       spacing: Spectra.look.space.xs
       Component.onCompleted: plugin.run(["uname", "-r"], (code, lines) => root.kernel = lines[0] ?? "")

       Repeater {
           model: Spectra.windows

           Text {
               required property var modelData
               text: modelData.class
               color: Spectra.theme.onSurface
               font.pixelSize: Spectra.look.type.body.size
               font.family: Spectra.look.fontFamily
           }
       }
       Text {
           text: "Linux " + root.kernel
           color: Spectra.theme.onSurfaceVariant
           font.pixelSize: Spectra.look.type.caption.size
           font.family: Spectra.look.fontFamily
       }
   }
   ```
4. **Check and place it:** `spectra plugin check ~/.config/spectra/plugins/window-count`, then `"plugin:window-count"` in `[bar] entries`. Save: the pill shows up; a click opens the popout.
5. **Change and reload:** edit a file, then `spectra plugin restart window-count`. A QML error stops the plugin (its program too) with the file and line in `spectra plugin list` and Settings › Plugins.

Complete ones (and a look with a program: [Reading the program](#reading-the-program)):
- **[`world-clock`](https://github.com/spectra-org/plugins/tree/master/world-clock)** (in the [examples repo](https://github.com/spectra-org/plugins)): all three slots, its settings (a list of zones), a shared non-visual helper (`Zones.qml`) used by every slot, `plugin.run` to ask `date` for the zones' offsets (Qt's JavaScript has no time zone database).
- **[`ws-windows`](../examples/plugins/ws-windows)** (in this repo): the windows on this monitor's workspace as glyphs, with a popout and a widget.

Colours and sizes come only from `Spectra.theme` and `Spectra.look`: never a colour literal, never a pixel size off the scale. Then the plugin follows the theme, the style (filled, outlined, flat) and the density like the rest of the shell.

## The folder and plugin.toml
```
world-clock/
  plugin.toml
  Bar.qml  Popout.qml  Widget.qml   (the slots; any names)
  Zones.qml  ZoneList.qml           (helpers, used by name from the slots)
```
```toml
name = "world-clock"    # the folder's name
version = "0.1.0"
description = "The time in other time zones"   # optional
api = "1"               # "1" or "1.x"
[look]                  # the slots it fills; a popout needs a bar slot
# [program] as well: docs/plugins/program.md
bar = "Bar.qml"
popout = "Popout.qml"
widget = "Widget.qml"
```
An api this Spectra does not have (2, or 1.x above its 1.2) is shown as "Incompatible" and not loaded.

## Turning it on
Put the folder in `~/.config/spectra/plugins/<name>/`, or name it anywhere:
```toml
[bar]
entries = ["workspaces", "plugin:world-clock", "spacer", "clock"]

[plugins.world-clock]
src = "~/code/world-clock"   # optional for a folder in ~/.config/spectra/plugins
settings = { zones = [{ label = "Tokyo", tz = "Asia/Tokyo" }] }   # handed over as plugin.settings

[plugins.world-clock.widget] # only to show the widget slot
position = "top-right"
monitor = "DP-1"             # empty: the first monitor
# follow (how it moves away when windows cover its spot, as the other widgets), size (the card's width, default 320)
```
Nix: `programs.spectra.plugins.world-clock = { src = ./world-clock; settings.zones = [ … ]; widget.position = "top-right"; };` (the bar entry goes in `programs.spectra.shell.settings.bar.entries`). The module checks the folder at build time, so a broken plugin fails the switch, not the shell.

A look that is not placed (no `plugin:<name>` entry, no widget table) is Off and never loaded. `enable = false` turns it off without removing it.

The slots: **bar** sits in the bar like any entry (the bar is vertical: keep it `look.barPillWidth` wide); **popout** opens beside the bar entry on `plugin.openPopout()` (the shell draws the panel around it); **widget** is a desktop card at `[plugins.<name>.widget]`'s place (the shell draws the card). Each slot is its own instance: state that more slots need goes in a helper each one creates (world-clock's `Zones.qml`) or comes from a command.

## Reference: a slot
Each slot file's root item declares `property var plugin`; Spectra sets it when it creates the item.
```qml
import QtQuick
import Spectra

Item {
    property var plugin
    implicitWidth: Spectra.look.barPillWidth
    implicitHeight: Spectra.look.barIconSize
    // ...
}
```
`Spectra` (one for all plugins, API 1.2):
- `api`: "1.2".
- `workspaces`: `[{id, name, monitor, active, focused, special}]`.
- `windows`: `[{id, class, icon, workspace, focused, floating, fullscreen}]`: the class and a Material Symbols glyph, never the title.
- `activeWorkspace(monitor)`, `windowsOn(workspaceId)`.
- `now`: the time as the bar's clock shows it (a `Date`, updated every minute): use it instead of your own timer.
- `modes` (the daemon's modes, e.g. `modes.gaming`), `sharing` (`{on, hides}`: hide private things while `on`).
- `theme`: the colour roles (`theme.primary`, `theme.surfaceContainerHigh`, ...); `look`: the size and spacing scale (`look.space.xs`, `look.barIconSize`, `look.radiusNormal`, `look.type.body.size`, `look.fontFamily`, ...). Use these, never colour literals or pixel sizes, so a plugin follows the theme and the style.

`plugin` (this plugin in this slot):
- `name`, `slot` ("bar", "popout", "widget", "window", "settings"; the last two: [places.md](places.md)), `monitor` (the connector the slot is on), `settings`.
- `value` (api 1.1): its program's latest value (`{text, icon, tooltip, state, ...}`), null without one; `running`: the program runs and has sent one.
- `data` (api 1.1): the `data` of that value, anything the program sends for the look; `onDataChanged` follows each change.
- `send(data)` (api 1.1): sends `data` (any JSON value) to its program.
- `run(cmd, done)`: runs a command in the daemon and calls `done(code, lines, error)` once it exits (30 s at most, 1000 lines). `cmd` is an argv array (`["nmcli", "-t", "device"]`) (a leading `~/` in a word is the home) or a string for `sh -c`.
- `stream(cmd, onLine, onExit)`: calls `onLine(line)` per line until it exits; returns an object with `stop()`. It stops when the slot goes away.
- `log(text)`: a line in the plugin's log (`~/.local/state/spectra/plugins/<name>.log`, Settings › Plugins › Open log). The commands' stderr and exit codes land there too.
- `openPopout()`, `closePopout()`: the bar slot opens its popout.
- `openWindow()`, `closeWindow()`, `windowOpen` (api 1.2): its window (`[look] window`, [places.md](places.md)).

## Reading the program
With `[program]` in `plugin.toml` as well, the program gives the data and the look draws it. The program puts anything in a value's `data` (a `state` message's, or an interval line's); the look reads it as `plugin.data`, and `plugin.send(x)` sends `x` back: a running program gets `{"type": "message", "data": x}`, an interval one runs at once with `SPECTRA_MESSAGE=x`. The smallest: [counter](../examples/plugins/counter) (its program counts, its `Bar.qml` draws the count and sends `1` on a click):
```qml
Text {
    text: root.plugin.data?.count ?? "…"
}
MouseArea {
    anchors.fill: parent
    onClicked: root.plugin.send(1)
}
```
A complete one: **[`disk-usage`](https://github.com/spectra-org/plugins/tree/master/disk-usage)** (a ring of the fullest disk in the bar, a bar per disk in the popout; a click on a disk sends the program `{"open": "/home"}`). Without a bar slot, a plugin with a program gets Spectra's standard entry and popout, and its look only the widget. Mind privacy yourself: while `Spectra.sharing.on`, hide what you would not show on a share.

## Imports, and what the check refuses
Plugins import Qt's modules, `Quickshell` and `Spectra`, and their own files by relative path. Refused at load: `Quickshell.Hyprland`, `Quickshell.Services.Mpris`, `Quickshell.Services.Notifications`, `Quickshell.Io`, Spectra's internal `qs.*` modules and paths that leave the folder. They reach the compositor, players, notifications and files directly, bypassing Spectra's privacy rules (no window titles, no track titles while sharing). `unsafe_imports = true` in `[plugins.<name>]` allows them.

This check is a guardrail against accidents, not a sandbox: a plugin runs in the shell's process and can do anything QML can. Install plugins you trust.

## Checking and debugging
- `spectra plugin check <folder>` checks plugin.toml, the slot files and the imports without a running shell.
- `spectra plugin list` shows each plugin's health; a QML error stops it with the file and line ("bar: Bar.qml:3:1: Expected token `}`") and one notification. The bar keeps a placeholder glyph where the entry was.
- After a change: `spectra plugin restart <name>` (or Restart in Settings › Plugins) reads the folder again and reloads it.
- `import Spectra` works under `spectra shell`, which sets `QML_IMPORT_PATH`; to run `qs -p shell/shell.qml` by hand, set `QML_IMPORT_PATH=shell/modules/plugins/import`.

# Writing a QML plugin

A QML plugin (decision 184, tier 2) is a folder of QML files that Spectra loads into the bar, a bar popout or a desktop widget. It runs inside the shell, so it looks like the rest of the shell and costs no extra process. The sample is [`docs/examples/plugins/ws-windows`](examples/plugins/ws-windows): the windows on the shown workspace.

Simpler things need no QML: a script whose output becomes a bar entry is a command module (`[[bar.custom]]`, docs/running.md, "plugins").

## The folder
```
ws-windows/
  plugin.toml
  Bar.qml  Popout.qml  Widget.qml  (and any helpers)
```
`plugin.toml`:
```toml
name = "ws-windows"     # the folder's name: lowercase letters, digits, -
version = "1.0.0"
api = "1"               # the API it was written for: "1" or "1.x"
kind = "qml"
[slots]                 # at least one; a popout needs a bar slot
bar = "Bar.qml"
popout = "Popout.qml"
widget = "Widget.qml"
```
An api this Spectra does not have (2, or 1.x above its 1.0) is shown as "Incompatible" and not loaded.

## Turning it on
Put the folder in `~/.config/spectra/plugins/<name>/`, or name it anywhere:
```toml
[bar]
entries = ["workspaces", "plugin:ws-windows", "spacer", "clock"]

[plugins.ws-windows]
src = "~/code/ws-windows"   # optional for a folder in ~/.config/spectra/plugins
settings = { max = 5 }      # handed to the plugin as plugin.settings

[plugins.ws-windows.widget] # only to show the widget slot
position = "top-right"
monitor = "DP-1"            # empty: the first monitor
```
Nix: `programs.spectra.plugins.ws-windows = { src = ./ws-windows; settings.max = 5; widget.position = "top-right"; };` (the bar entry goes in `programs.spectra.shell.settings.bar.entries`). The module checks the folder at build time, so a broken plugin fails the switch, not the shell.

A plugin that is not placed (no `plugin:<name>` entry, no widget table) is Off and never loaded. `enable = false` turns it off without removing it.

## Writing a slot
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
`Spectra` (one for all plugins, API 1.0):
- `api`: "1.0".
- `workspaces`: `[{id, name, monitor, active, focused, special}]`.
- `windows`: `[{id, class, icon, workspace, focused, floating, fullscreen}]`: the class and a Material Symbols glyph, never the title.
- `activeWorkspace(monitor)`, `windowsOn(workspaceId)`.
- `modes` (the daemon's modes, e.g. `modes.gaming`), `sharing` (`{on, hides}`: hide private things while `on`).
- `theme`: the colour roles (`theme.primary`, `theme.surfaceContainerHigh`, ...); `look`: the size and spacing scale (`look.space.xs`, `look.barIconSize`, `look.radius`, ...). Use these, never colour literals or pixel sizes, so a plugin follows the theme and the style.

`plugin` (this plugin in this slot):
- `name`, `slot` ("bar", "popout", "widget"), `monitor` (the connector the slot is on), `settings`.
- `run(cmd, done)`: runs a command in the daemon and calls `done(code, lines, error)` once it exits (30 s at most, 1000 lines). `cmd` is an argv array (`["nmcli", "-t", "device"]`) or a string for `sh -c`.
- `stream(cmd, onLine, onExit)`: calls `onLine(line)` per line until it exits; returns an object with `stop()`. It stops when the slot goes away.
- `log(text)`: a line in the plugin's log (`~/.local/state/spectra/plugins/<name>.log`, Settings › Plugins › Open log). The commands' stderr and exit codes land there too.
- `openPopout()`, `closePopout()`: the bar slot opens its popout.

## Imports, and what the check refuses
Plugins import Qt's modules, `Quickshell` and `Spectra`, and their own files by relative path. Refused at load: `Quickshell.Hyprland`, `Quickshell.Services.Mpris`, `Quickshell.Services.Notifications`, `Quickshell.Io`, Spectra's internal `qs.*` modules and paths that leave the folder. They reach the compositor, players, notifications and files directly, bypassing Spectra's privacy rules (no window titles, no track titles while sharing). `unsafe_imports = true` in `[plugins.<name>]` allows them.

This check is a guardrail against accidents, not a sandbox: a plugin runs in the shell's process and can do anything QML can. Install plugins you trust.

## Checking and debugging
- `spectra plugin check <folder>` checks plugin.toml, the slot files and the imports without a running shell.
- `spectra plugin list` shows each plugin's health; a QML error stops it with the file and line ("bar: Bar.qml:3:1: Expected token `}`") and one notification. The bar keeps a placeholder glyph where the entry was.
- After a change: `spectra plugin restart <name>` (or Restart in Settings › Plugins) reads the folder again and reloads it.
- `import Spectra` works under `spectra shell`, which sets `QML_IMPORT_PATH`; to run `qs -p shell/shell.qml` by hand, set `QML_IMPORT_PATH=shell/modules/plugins/import`.

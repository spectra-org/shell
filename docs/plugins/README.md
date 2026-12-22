# Plugins

Your own entries in the bar, with a popout and a desktop widget, next to Spectra's own. The docs site's [Plugins](https://spectra-org.github.io/configure/plugins/) page shows the first three sections below: keep them short and plain; details go in "More on using plugins" and the guides.

## What plugins are
A plugin adds your own entry to the bar. It is a folder with a `plugin.toml` and one or both of two parts.

### A program
Any command or program, in any language. It gives the data: the entry's text and icon, popup rows, notifications. Spectra draws them in its own style.

### A look
QML files that draw the entry, popup or widget your own way.

### Both
The program gives the data, the look draws it and sends the program messages.

## Using a plugin
Add it to the bar, and Spectra runs it.

### Add one
1. Put its folder in `~/.config/spectra/plugins/`.
2. Add `plugin:<name>` to the bar's entries.
3. Save the config.

```toml
[bar]
entries = ["workspaces", "plugin:world-clock", "clock"]
```

### If one breaks
Spectra restarts it a few times, then stops it and tells you. The rest of the shell keeps running. Settings › Plugins shows its log and a Restart button.

## Making a plugin
Start from the smallest one. The guides go step by step.

### The smallest ones

#### A program
A folder with this one file. Guide: [the program](program.md).

[free-space/plugin.toml](../examples/plugins/free-space/plugin.toml)

#### A look
A folder with these two files. Guide: [the look](look.md).

[window-count/plugin.toml](../examples/plugins/window-count/plugin.toml)

[window-count/Bar.qml](../examples/plugins/window-count/Bar.qml)

#### Both
The program counts, the look draws the count and sends a click.

[counter/plugin.toml](../examples/plugins/counter/plugin.toml)

[counter/counter](../examples/plugins/counter/counter)

[counter/Bar.qml](../examples/plugins/counter/Bar.qml)

### Try it
1. `spectra plugin check <folder>` finds mistakes first.
2. `spectra plugin list` shows if it runs, and why not.
3. `spectra plugin restart <name>` loads your changes.

## More on using plugins
- **Where they come from:** a folder in `~/.config/spectra/plugins/<name>/` is found by itself; elsewhere, name it with `[plugins.<name>] src = "…"`. A program without a folder: `[plugins.<name>] exec = "…"` (a running program).
- **In config.toml alone:** a `[[bar.custom]]` table is a small plugin with a program: `name` plus the fields of `[program]` ([disk.toml](../examples/plugins/disk.toml)). Place it with `plugin:<name>` (`custom:<name>` works too).
- **Names:** letters, digits, `-` and `_` (a folder's: lowercase letters, digits and `-`), unique across folders and `[[bar.custom]]`.
- **Settings:** `[plugins.<name>.settings]` goes to the plugin (the look's `plugin.settings`, the program's `welcome` and `SPECTRA_SETTINGS`), checked against what it declares and with its defaults filled in; `enable = false` turns it off. A look's widget is placed by `[plugins.<name>.widget]`.
- **Nix:** `programs.spectra.plugins.<name> = { src = ./world-clock; settings = { … }; };`, or `package = …;` for a plugin packaged as its folder (the examples repo's `packages.<system>.<name>`); the switch runs `spectra plugin check`, so a broken plugin fails the build. `[[bar.custom]]`: `programs.spectra.shell.settings.bar.custom`.
- **Health:** Off (not placed), Starting, Running, Backing off (restarts after 1, 5, 10, 30, 60 s), Stopped (five failures or a QML error) or Incompatible. A stop hides its entry, sends one notification and puts a red dot on Settings › Plugins. A look that fails stops its program too, until a restart. Logs: `~/.local/state/spectra/plugins/<name>.log`.
- **Trying one on a copy of your config:** stop yours (`systemctl --user stop spectra.service`), then `SPECTRA_CONFIG=<the copy> spectra shell`. The [examples repo](https://github.com/spectra-org/plugins)'s `tools/try` does that with its examples.

## The examples
- **[`git-repos`](https://github.com/spectra-org/plugins/tree/master/git-repos)** (a program, run every 30 s, Python): how many git repos under a folder have uncommitted or unpushed work; the popout lists them, a pick opens a terminal there.
- **[`vpn-switch`](https://github.com/spectra-org/plugins/tree/master/vpn-switch)** (a running program, Python, a dummy): switches between VPN connections with a menu, a busy state and notifications, without connecting anything.
- **[`world-clock`](https://github.com/spectra-org/plugins/tree/master/world-clock)** (a look: bar, popout and widget): the time in other time zones.
- **[`disk-usage`](https://github.com/spectra-org/plugins/tree/master/disk-usage)** (both: a running Python program and a look): the fullest disk as a ring in the bar, a bar per disk in the popout; a click on a disk asks the program to open it.
- **[`ws-windows`](../examples/plugins/ws-windows)** (a look, in this repo): the windows on the shown workspace, a glyph each.
- The smallest ones, above: [`free-space`](../examples/plugins/free-space), [`window-count`](../examples/plugins/window-count), [`counter`](../examples/plugins/counter); `nix flake check` runs `spectra plugin check` on them.

The first four live in [spectra-org/plugins](https://github.com/spectra-org/plugins): a folder each (the plugin, a README, an `example.toml`, a Nix package of the folder; the flake has them as `packages.<system>.<name>`). The docs site shows them with pictures, their config and their code: [Plugins](https://spectra-org.github.io/configure/plugins/). Three sh scripts in this repo serve the live checks, NetworkManager VPNs both ways: [`vpn-ctl.sh`](../examples/vpn-ctl.sh) (an interval or stream program) and [`vpn-plugin.sh`](../examples/vpn-plugin.sh) (a running program built on it, with the helper [`spectra-plugin.sh`](../examples/spectra-plugin.sh)). They switch real connections: try them only against a fake `nmcli`.

## Reference
- [The program](program.md) (modes, the line format, the fields of `[program]` and `[[bar.custom]]`), [the look](look.md) (slots, the `Spectra` and `plugin` objects), a running program's [protocol](protocol.md), and [settings, launcher commands and a window](places.md) (api 1.2).
- The daemon side (the `plugin` op, `state.plugins`): [protocol.md](../protocol.md). How it is built: [crates/plugins](../../crates/plugins/README.md). Why it looks like this: [decision 184](../decisions/184-plugins.md).

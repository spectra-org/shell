# Plugins

Your own entries in the bar, with a popout and a desktop widget, next to Spectra's own. The docs site's [Plugins](https://spectra-org.github.io/configure/plugins/) page shows the first three sections below: keep them short and plain; details go in "More on using plugins" and the per-kind guides.

## What plugins are
A plugin adds your own entry to the bar. There are three kinds.

### Command module
A command whose output Spectra shows in the bar. Good for a number or a status.

### QML plugin
A folder of QML files that draws its own bar entry, popup and desktop widget. Good for your own look.

### Process plugin
A program that keeps running and talks to Spectra. Good for things that change by themselves.

## Using a plugin
Add it to the bar, and Spectra runs it.

### Add one
1. Put its folder in `~/.config/spectra/plugins/`.
2. Add `plugin:<name>` to the bar's entries.
3. Save the config.

```toml
[bar]
entries = ["workspaces", "spacer", "plugin:world-clock", "clock"]
```

### If one breaks
Spectra restarts it a few times, then stops it and tells you. The rest of the shell keeps running. Settings › Plugins shows its log and a Restart button.

## Making a plugin
Start from the smallest plugin of its kind. The guides go step by step.

### The smallest of each kind

#### Command module
Add this to your config. Guide: [command modules](command.md).

[disk.toml](../examples/plugins/disk.toml)

#### QML plugin
A folder with these two files. Guide: [QML plugins](qml.md).

[window-count/plugin.toml](../examples/plugins/window-count/plugin.toml)

[window-count/Bar.qml](../examples/plugins/window-count/Bar.qml)

#### Process plugin
A program in any language that reads and prints lines of JSON. Guide: [process plugins](process.md).

[counter/counter](../examples/plugins/counter/counter)

[counter/plugin.toml](../examples/plugins/counter/plugin.toml)

### Try it
1. `spectra plugin check <folder>` finds mistakes first.
2. `spectra plugin list` shows if it runs, and why not.
3. `spectra plugin restart <name>` loads your changes.

## More on using plugins
- **Where they come from:** a folder in `~/.config/spectra/plugins/<name>/` is found by itself; elsewhere, name it with `[plugins.<name>] src = "…"`. A process plugin can also be a program: `[plugins.<name>] exec = "…"`. A command module is a `[[bar.custom]]` table, placed with `custom:<name>`.
- **Names:** letters, digits, `-` and `_` (a QML plugin's folder: lowercase letters, digits and `-`), unique across the three kinds.
- **Settings:** `[plugins.<name>.settings]` goes to the plugin as it is; `enable = false` turns it off. A QML plugin's widget is placed by `[plugins.<name>.widget]`.
- **Nix:** `programs.spectra.plugins.<name> = { src = ./world-clock; settings = { … }; };`, or `package = pkgs.my-plugin;` for a process plugin; the switch runs `spectra plugin check`, so a broken plugin fails the build. Command modules: `programs.spectra.shell.settings.bar.custom`.
- **Health:** Off (not placed), Starting, Running, Backing off (restarts after 1, 5, 10, 30, 60 s), Stopped (five failures or a QML error) or Incompatible. A stop hides its entry, sends one notification and puts a red dot on Settings › Plugins. Logs: `~/.local/state/spectra/plugins/<name>.log`.
- **Trying one on a copy of your config:** stop yours (`systemctl --user stop spectra.service`), then `SPECTRA_CONFIG=<the copy> spectra shell`. The [examples repo](https://github.com/spectra-org/plugins)'s `tools/try` does that with its examples.

## The examples
- **[`git-repos`](https://github.com/spectra-org/plugins/tree/master/git-repos)** (command module, Python): how many git repos under a folder have uncommitted or unpushed work; the popout lists them, a pick opens a terminal there.
- **[`world-clock`](https://github.com/spectra-org/plugins/tree/master/world-clock)** (QML plugin, all three slots): the time in other time zones in the bar, a popout and a desktop widget.
- **[`vpn-switch`](https://github.com/spectra-org/plugins/tree/master/vpn-switch)** (process plugin, Python, a dummy): switches between VPN connections with a menu, a busy state and notifications, without connecting anything.
- **[`ws-windows`](../examples/plugins/ws-windows)** (QML plugin, in this repo): the windows on the shown workspace, a glyph each.
- The smallest of each kind, above: [`disk.toml`](../examples/plugins/disk.toml), [`window-count`](../examples/plugins/window-count), [`counter`](../examples/plugins/counter); `nix flake check` runs `spectra plugin check` on them.

The first three live in [spectra-org/plugins](https://github.com/spectra-org/plugins): a folder each (the plugin, a README, an `example.toml`, a Nix package; the flake has them as `packages.<system>.<name>`). The docs site shows them with pictures, their config and their code: [Plugins](https://spectra-org.github.io/configure/plugins/). Three sh scripts in this repo serve the live checks, NetworkManager VPNs both ways: [`vpn-ctl.sh`](../examples/vpn-ctl.sh) (a command module) and [`vpn-plugin.sh`](../examples/vpn-plugin.sh) (a process plugin built on it, with the helper [`spectra-plugin.sh`](../examples/spectra-plugin.sh)). They switch real connections: try them only against a fake `nmcli`.

## Reference
- [Command modules](command.md), [QML plugins](qml.md), [process plugins](process.md) and their [protocol](protocol.md).
- The daemon side (the `plugin` op, `state.plugins`): [protocol.md](../protocol.md). How it is built: [crates/plugins](../../crates/plugins/README.md). Why it looks like this: [decision 184](../decisions/184-plugins.md).

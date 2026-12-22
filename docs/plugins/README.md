# Plugins

Your own entries in the bar, with a popout and a desktop widget, next to Spectra's own. The docs site's [Plugins](https://spectra-org.github.io/configure/plugins/) page is made from the first three sections below: keep them short, the per-kind guides hold the rest.

## What plugins are
A plugin is one of three kinds. All three get a bar entry with a popout, a card in Settings › Plugins, a health and a log; they differ in what you write and how much of the look is yours.

| | [Command module](command.md) | [QML plugin](qml.md) | [Process plugin](process.md) |
|---|---|---|---|
| What you write | a command that prints a line | a folder of QML files | a program that speaks JSON lines |
| How it runs | every `interval` s, or once as a stream | inside the shell, no process of its own | started once, kept running |
| What it shows | a glyph and a text, a popout of rows | its own bar entry, popout and desktop widget | a glyph and a text, a popout of rows, notifications |
| Pick it for | a value now and then: a count, a status; Waybar's `custom` scripts as they are | your own look, a widget, Spectra's live data (workspaces, windows, the theme) | state that outlives a command: events you follow, a connection you hold |

## Using a plugin
- **Get it:** a QML or process plugin is a folder. One in `~/.config/spectra/plugins/<name>/` is found by itself; one elsewhere is named in `[plugins.<name>] src = "…"`. A process plugin may also be just a program: `[plugins.<name>] exec = "…"`. A command module is a `[[bar.custom]]` table in config.toml, nothing else.
- **Its name** (letters, digits, `-` and `_`; a QML plugin's folder: lowercase letters, digits and `-`) is unique across the three kinds: it is the entry, the log file and the Settings card.
- **Place it:** a plugin runs only where it is placed. Its entry goes in `[bar] entries`: `plugin:<name>` for a QML or process plugin, `custom:<name>` for a command module; a QML plugin's widget is placed by `[plugins.<name>.widget]` (`position`, `monitor`, `size`).
  ```toml
  [bar]
  entries = ["workspaces", "spacer", "custom:git-repos", "plugin:world-clock", "clock"]
  ```
- **Set it up:** `[plugins.<name>.settings]` is handed to the plugin as it is; `enable = false` turns it off without removing it. The config is reloaded on save, and a changed plugin starts again by itself.
- **With Nix:** `programs.spectra.plugins.<name> = { src = ./world-clock; settings = { … }; };`, or `package = pkgs.my-plugin;` for a process plugin; the switch runs `spectra plugin check` on it, so a broken plugin fails the build, not the shell. Command modules: `programs.spectra.shell.settings.bar.custom`.
- **Watch it:** Settings › Plugins has a card per plugin: its health (Off, Starting, Running, Backing off, Stopped, Incompatible), its log's last lines, **Restart** and **Open log**. From a terminal: `spectra plugin list`; the log is `~/.local/state/spectra/plugins/<name>.log`.
- **When one breaks:** it starts again after 1, 5, 10, 30 and 60 s; after five failures (or one QML error) it stops, its entry hides, one notification says so and Settings › Plugins gets a red dot. The rest of the shell runs on.

## Making a plugin
Start from the smallest one of its kind below, or copy an example. Each kind has a step-by-step guide.

### Command module
A command whose output line is the entry; the config is all of it. Print JSON instead of text for a tooltip, a state colour or a percentage; a `menu` command fills the popout. Guide: [command.md](command.md).

[disk.toml](../examples/plugins/disk.toml)

### QML plugin
A folder with a `plugin.toml` and a QML file per slot (`bar`, `popout`, `widget`). `Spectra` gives the data (workspaces, windows, settings) and the look: colours and sizes only from `Spectra.theme` and `Spectra.look`. Guide: [qml.md](qml.md).

[window-count/plugin.toml](../examples/plugins/window-count/plugin.toml)

[window-count/Bar.qml](../examples/plugins/window-count/Bar.qml)

### Process plugin
A program in any language: it says `hello`, gets `welcome` with its settings, then sends `state` (and `menu`, `notify`) and answers `click`, `scroll`, `pick`. Guide: [process.md](process.md), every message: [protocol.md](protocol.md).

[counter/counter](../examples/plugins/counter/counter)

[counter/plugin.toml](../examples/plugins/counter/plugin.toml)

### The dev loop
1. `spectra plugin check <folder>`: the manifest, the slot files, the imports, the program. It needs no running shell.
2. Place it and save the config; `spectra plugin list` shows its health, and why when it isn't Running.
3. After an edit: `spectra plugin restart <name>` (or Restart in Settings).
4. To try one without touching your config, run a second Spectra on a copy: stop yours (`systemctl --user stop spectra.service`), then `SPECTRA_CONFIG=<the copy> spectra shell`. The [examples repo](https://github.com/spectra-org/plugins)'s `tools/try` does that with its examples.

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

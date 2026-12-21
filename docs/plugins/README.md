# Plugins: how to write one

Spectra takes plugins of three kinds (decision 184). They all show up in the same places: a bar entry with a popout, Settings › Plugins, `spectra plugin list`, and a log per plugin.

| | [Command module](command.md) | [QML plugin](qml.md) | [Process plugin](process.md) |
|---|---|---|---|
| What you write | a command that prints a line | a folder of QML files | a program that speaks JSON lines on stdin/stdout |
| Language | anything (a shell line, a script) | QML and JavaScript | anything that can print and read lines |
| Where it runs | the daemon runs it, every `interval` s or once as a stream | inside the shell (no extra process) | the daemon starts it and keeps it running |
| Where it shows | a bar entry (glyph and text) and a popout of rows | its own bar entry, popout and desktop widget, drawn by you | a bar entry and a popout of rows, like a command module |
| Configured by | `[[bar.custom]]` in config.toml | a folder with `plugin.toml`, `[plugins.<name>]` | `[plugins.<name>] exec`, or a folder with `plugin.toml` |
| Placed by | `custom:<name>` in `[bar] entries` | `plugin:<name>`, `[plugins.<name>.widget]` | `plugin:<name>` |
| Example | [`git-repos`](https://github.com/spectra-org/plugins/tree/master/git-repos) | [`world-clock`](https://github.com/spectra-org/plugins/tree/master/world-clock), [`ws-windows`](../examples/plugins/ws-windows) | [`vpn-switch`](https://github.com/spectra-org/plugins/tree/master/vpn-switch) |

## Which one
- **A value now and then** (a count, a status, a percentage), maybe with a few actions: a **command module**. A line of config and a script you probably have already; Waybar's `custom` scripts work as they are.
- **Your own look**, a desktop widget, or Spectra's live data (workspaces, windows, the theme): a **QML plugin**. It draws what it likes with the shell's colours and sizes.
- **State that lives longer than one command**, events you follow, a connection you hold, or notifications: a **process plugin**. One program for the whole session instead of a command per click or poll.

## Placing and turning on
A plugin runs only where it is placed: one without a bar entry (or widget table) is **Off** and never starts. A process plugin without `on_demand` is the exception: it runs while enabled, placed or not, so it can only send notifications.
```toml
[bar]
entries = ["workspaces", "spacer", "custom:git-repos", "plugin:world-clock", "plugin:vpn-switch", "clock"]
```
`enable = false` in `[plugins.<name>]` turns a QML or process plugin off without removing it; a command module goes off by taking its entry out. The config is reloaded on save: a changed plugin starts again by itself.

Names: letters, digits, `-` and `_` (a QML plugin's folder: lowercase letters, digits and `-`), unique across all three kinds. The name is the entry (`custom:<name>`, `plugin:<name>`), the log file and the Settings card.

## Health, logs and restarts
- Every plugin has a health: **Off** (not placed), **Starting**, **Running**, **Backing off** (it failed and starts again after 1, 5, 10, 30, 60 s), **Stopped** (failed five times, or a QML error) or **Incompatible** (it needs a newer api).
- When it stops: its bar entry hides (a QML plugin keeps a placeholder glyph), one notification "Plugin <name> stopped" with Open log and Settings, and a red dot on Settings › Plugins.
- **Settings › Plugins** shows a card per plugin: its kind, source, health, why it stopped and since when, the log's last lines, **Restart** and **Open log**.
- **Logs:** `~/.local/state/spectra/plugins/<name>.log`: the plugin's stderr, failed runs with their exit codes, its own `log` lines.

## The dev loop
1. Write it next to the example of its kind (below): copy the closest one.
2. Check it: `spectra plugin check <folder>` (QML and process plugins with a `plugin.toml`: the manifest, the slot files, the imports, the program). It needs no running shell.
3. Place it in your config (above) and save: the daemon reloads the config.
4. Look: `spectra plugin list` (health and why), the log, Settings › Plugins.
5. After an edit: `spectra plugin restart <name>` (or Restart in Settings): a QML plugin reads its folder again, a process plugin starts again, a command module runs again with its tries reset.

**Trying one without changing your config:** copy your config, add the plugin to the copy and run a second Spectra on it with `SPECTRA_CONFIG=<the copy> spectra shell`, after stopping yours (`systemctl --user stop spectra.service`: one shell owns the bar, the notifications and the daemon socket). The [examples repo](https://github.com/spectra-org/plugins) has an `example.toml` per plugin (its config snippet) and `tools/try`, which does exactly this, merging every example into a temporary copy of your config.

## With Nix
- A command module: `programs.spectra.shell.settings.bar.custom = [{ name = "git-repos"; exec = "…"; }];`
- A QML plugin: `programs.spectra.plugins.<name> = { src = ./world-clock; settings = { … }; widget.position = "top-right"; };`. The module runs `spectra plugin check` on the folder at build time, so a broken plugin fails the switch, not the shell.
- A process plugin: `programs.spectra.plugins.<name> = { package = pkgs.my-plugin; on_demand = true; settings = { … }; };` (its `meta.mainProgram` becomes `exec`), or `exec`, `args`, `env`.
- The bar entries go in `programs.spectra.shell.settings.bar.entries`. Every option: [options.md](../options.md) (`programs.spectra.plugins`).

## The examples
- **[`git-repos`](https://github.com/spectra-org/plugins/tree/master/git-repos)** (command module, Python): how many git repos under a folder have uncommitted or unpushed work; the popout lists them, a pick opens a terminal there.
- **[`world-clock`](https://github.com/spectra-org/plugins/tree/master/world-clock)** (QML plugin, all three slots): the time in other time zones in the bar, a popout and a desktop widget.
- **[`vpn-switch`](https://github.com/spectra-org/plugins/tree/master/vpn-switch)** (process plugin, Python, a dummy): switches between VPN connections with a menu, a busy state and notifications, without connecting anything.
- **[`ws-windows`](../examples/plugins/ws-windows)** (QML plugin, in this repo): the windows on the shown workspace, a glyph each.

The first three live in [spectra-org/plugins](https://github.com/spectra-org/plugins): a folder each (the plugin, a README, an `example.toml`, a Nix package; the flake has them as `packages.<system>.<name>`). The docs site shows them with pictures, their config and their code: [Plugins](https://spectra-org.github.io/configure/plugins/). Three sh scripts in this repo serve the live checks, NetworkManager VPNs both ways: [`vpn-ctl.sh`](../examples/vpn-ctl.sh) (a command module) and [`vpn-plugin.sh`](../examples/vpn-plugin.sh) (a process plugin built on it, with the helper [`spectra-plugin.sh`](../examples/spectra-plugin.sh)). They switch real connections: try them only against a fake `nmcli`.

## Reference
- [Command modules](command.md), [QML plugins](qml.md), [process plugins](process.md) and their [protocol](protocol.md).
- The daemon side (the `plugin` op, `state.plugins`): [protocol.md](../protocol.md). How it is built: [crates/plugins](../../crates/plugins/README.md). Why it looks like this: [decision 184](../decisions/184-plugins.md).

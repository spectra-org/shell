# A plugin's program

A plugin's program gives its data: the bar entry's text, glyph and state, the popout's rows, notifications. Spectra runs it and restarts it when it fails; without a [look](look.md) it draws the entry and the popout in its own style, with one the look reads the data and draws it. Overview: [README.md](README.md).

It runs in one of two ways (`mode`):
- **`interval`** (the default): Spectra runs it every `interval` seconds and reads the line it prints. For a number or a status.
- **`running`**: Spectra starts it once and keeps it running; it talks with Spectra in JSON lines on its stdin and stdout ([protocol.md](protocol.md)). For a program that follows events, holds state or keeps a connection.

## In five steps
1. **A command that prints one line.** Free space on `/`:
   ```sh
   df -h --output=avail / | tail -n 1 | tr -d ' '
   ```
2. **A folder** `~/.config/spectra/plugins/free-space/` with `plugin.toml`:
   ```toml
   name = "free-space"
   version = "0.1.0"
   api = "1"

   [program]
   exec = "df -h --output=avail / | tail -n 1 | tr -d ' '"
   interval = 60
   icon = "hard_drive"
   ```
3. **Place it:** `"plugin:free-space"` in `[bar] entries`. Save: the entry shows `hard_drive` over "112G", every 60 s anew.
4. **JSON for more:** a line may be a JSON object. A script `free-space` beside `plugin.toml` (executable), and `exec = "./free-space"`:
   ```sh
   #!/bin/sh
   used=$(df --output=pcent / | tail -n 1 | tr -dc 0-9)
   state=on; [ "$used" -gt 90 ] && state=warn
   printf '{"text":"%s%%","tooltip":"%s%% of / used","state":"%s"}\n' "$used" "$used" "$state"
   ```
   `warn` colours the entry. A `menu` command printing one JSON row per line gives a popout; a picked row runs its `exec`:
   ```toml
   menu = "echo '{\"label\":\"Open the disk usage\",\"icon\":\"pie_chart\",\"exec\":\"baobab\"}'"
   ```
5. **Check it:** `spectra plugin check ~/.config/spectra/plugins/free-space`, then `spectra plugin list` (Running, or why not; stderr lands in `~/.local/state/spectra/plugins/free-space.log`). After an edit: `spectra plugin restart free-space`.

A running program instead: `mode = "running"` and a program that says `hello` and answers messages; the smallest is the [counter](../examples/plugins/counter/counter), the full story [protocol.md](protocol.md).

Complete ones in the [examples repo](https://github.com/spectra-org/plugins): **[`git-repos`](https://github.com/spectra-org/plugins/tree/master/git-repos)** (interval, Python: `status` and `menu` commands, its settings in `SPECTRA_SETTINGS`), **[`vpn-switch`](https://github.com/spectra-org/plugins/tree/master/vpn-switch)** (running, Python: a menu with ids, a busy state, notifications) and **[`disk-usage`](https://github.com/spectra-org/plugins/tree/master/disk-usage)** (running, with a look: its data and its look's messages).

## In config.toml alone: `[[bar.custom]]`
A small plugin needs no folder: a `[[bar.custom]]` table is one with a program, `name` plus the fields below ([disk.toml](../examples/plugins/disk.toml)). Place it with `plugin:<name>` (`custom:<name>` too). Waybar's `custom` scripts work there mostly unchanged: the line keys are Waybar's.

## Reference

### `[program]` (and `[[bar.custom]]`)
| key | default | |
|---|---|---|
| `exec` | | the command, run with `sh -c` in the plugin's folder (so `./x`, `~`, pipes and quotes work) |
| `mode` | `"interval"` | `interval`: run every `interval` s, its last line counts (30 s timeout); `running`: run once and keep it running, it speaks [the protocol](protocol.md); `stream`: run once and keep it running, every line is a new value (Waybar's continuous scripts; it gets no messages) |
| `interval` | 5 | seconds between runs (1–86400) |
| `on_click`, `on_right_click`, `on_middle_click` | | a command per button (a left click opens the popout instead when there is a `menu`); not with `running` (it gets the clicks as messages) |
| `on_scroll_up`, `on_scroll_down` | | a command per wheel direction over the entry; not with `running` |
| `menu` | | a command printing the popout's rows; not with `running` (it sends `menu`) |
| `icon` | `extension` | a Material Symbols name, when a value names none |
| `private` | false | hide the text, the tooltip and the menu's labels while you share your screen (the glyph stays) |
| `env` | | added to its environment |
| `on_demand` | false | `running` in a folder: start it only while an entry places the plugin (without it, it runs while enabled, e.g. one that only notifies). A `[[bar.custom]]` always waits for its entry |

After a click, scroll or pick, an interval program runs again at once, so the entry shows the new state. The click commands run detached; their output goes to the log. `[plugins.<name>]` may set `exec`, `args` (words added to it, quoted; a leading `~/` is still the home), `env` and `on_demand` over the folder's.

### A value (an interval or stream line)
Plain text (the entry's text), or JSON:

| field | |
|---|---|
| `text` | the entry's text (short: the bar is narrow; `alt` wins when set) |
| `alt` | a shorter text for the entry (Waybar's `alt`) |
| `icon` | a Material Symbols name |
| `tooltip` | the popout's text |
| `state` | `on`, `off`, `busy`, `warn`, `error`: the entry's colour (`busy` turns an arc round the glyph) |
| `data` | anything: the look reads it as `plugin.data` |
| `class`, `percentage` | Waybar's; read and kept |

An optional first line `{"version":1}` names the format; a newer version stops it as Incompatible. A line that doesn't parse keeps the last value and shows a warning in Settings. A running program sends the same fields as a `state` message.

### A menu row
One JSON object per line: `label`, `sub` (a second line), `icon`, `checked` (a check mark), `exec` (run when it is picked, in the folder; it stays in the daemon and never reaches the shell). After a pick the program and the menu run again.

### Environment and failure
- Every command gets `SPECTRA_PLUGIN=<name>` and `SPECTRA_SETTINGS` (the `[plugins.<name>.settings]` table as JSON), plus `env`; a look's `plugin.send(data)` runs an interval program at once with `SPECTRA_MESSAGE=<data as JSON>`. Each run is its own process group; stderr goes to the log.
- An exit with an error, a timeout or a stream that ends hides the entry and starts it again after 1, 5, 10, 30, 60 s; a stream or running program up 60 s or a good interval run resets the count. After the fifth failure it stops: one notification, the red dot on Settings › Plugins. `spectra plugin restart <name>` starts it again.
- Waybar's config keys (`return-type`, `format`, `signal`) have no counterpart here: an unknown key is a config error.

### Nix
```nix
programs.spectra.plugins.free-space.src = ./free-space;
# or, in config.toml alone:
programs.spectra.shell.settings.bar.custom = [{ name = "disk"; exec = "${pkgs.my-disk}/bin/disk"; interval = 60; }];
```
A packaged folder brings its program's interpreter and tools, so they need not be on your PATH (the examples repo's `package.nix` files show how).

# Command modules

A command module is a command whose output becomes a bar entry, like Waybar's `custom` module. Spectra runs it, draws the entry (a glyph over a short text) and its popout, and restarts it when it fails. No files besides the command; the config is all of it. Overview of the three kinds: [README.md](README.md).

## In five steps
1. **A command that prints one line.** Free space on `/`:
   ```sh
   df -h --output=avail / | tail -n 1 | tr -d ' '
   ```
2. **The module and its entry** in `~/.config/spectra/config.toml`:
   ```toml
   [bar]
   entries = ["workspaces", "spacer", "custom:disk", "clock"]

   [[bar.custom]]
   name = "disk"
   exec = "df -h --output=avail / | tail -n 1 | tr -d ' '"
   interval = 60
   icon = "hard_drive"
   ```
   Save: the daemon reloads the config and the entry shows `hard_drive` over "112G", every 60 s anew.
3. **JSON for more:** a line may be a JSON object instead of text. A script `~/bin/disk`:
   ```sh
   #!/bin/sh
   used=$(df --output=pcent / | tail -n 1 | tr -dc 0-9)
   state=on; [ "$used" -gt 90 ] && state=warn
   printf '{"text":"%s%%","tooltip":"%s%% of / used","state":"%s","percentage":%s}\n' \
       "$used" "$used" "$state" "$used"
   ```
   and `exec = "~/bin/disk"`. `warn` colours the entry.
4. **A popout:** `menu` names a command printing one JSON row per line; a picked row runs its `exec`.
   ```toml
   menu = "echo '{\"label\":\"Open the disk usage\",\"icon\":\"pie_chart\",\"exec\":\"baobab\"}'"
   ```
   Hovering the entry opens the popout (its text, tooltip and these rows); with a `menu`, a click opens it too.
5. **Check it:** `spectra plugin list` shows `disk` Running; a failing command shows why there and in `~/.local/state/spectra/plugins/disk.log`.

Complete ones: **[`git-repos`](https://github.com/spectra-org/plugins/tree/master/git-repos)** (in the [examples repo](https://github.com/spectra-org/plugins)): a Python script with `status`, `menu` and `open` commands, the popout listing the repos with open work; [`vpn-ctl.sh`](../examples/vpn-ctl.sh) (in this repo, sh): NetworkManager's VPNs in `stream` mode with clicks, the wheel and a menu (it switches real connections).

## Reference

### `[[bar.custom]]`
| key | default | |
|---|---|---|
| `name` | | the entry `custom:<name>` and the log's name: letters, digits, `-`, `_` |
| `exec` | | the command, run with `sh -c` (so `~`, pipes and quotes work) |
| `mode` | `"interval"` | `interval`: run every `interval` s, its last line counts (30 s timeout); `stream`: run once and keep it running, every line is a new value |
| `interval` | 5 | seconds between runs (1–86400) |
| `on_click`, `on_right_click`, `on_middle_click` | | a command per button (a left click opens the popout instead when there is a `menu`) |
| `on_scroll_up`, `on_scroll_down` | | a command per wheel direction over the entry |
| `menu` | | a command printing the popout's rows |
| `icon` | | a Material Symbols name, when a line names none |
| `private` | false | hide the text, the tooltip and the menu's labels while you share your screen (the glyph stays) |

After a click, scroll or pick, the module runs again at once (interval mode), so the entry shows the new state. The click commands run detached; their output goes to the log.

### A line
Plain text (the entry's text), or JSON:

| field | |
|---|---|
| `text` | the entry's text (short: the bar is narrow; `alt` wins when set) |
| `alt` | a shorter text for the entry (Waybar's `alt`) |
| `icon` | a Material Symbols name |
| `tooltip` | the popout's text |
| `state` | `on`, `off`, `busy`, `warn`, `error`: the entry's colour (`busy` turns an arc round the glyph) |
| `class`, `percentage` | Waybar's; read and kept |

An optional first line `{"version":1}` names the format; a newer version stops the module as Incompatible. A line that doesn't parse keeps the last value and shows a warning in Settings.

### A menu row
One JSON object per line: `label`, `sub` (a second line), `icon`, `checked` (a check mark), `exec` (run when it is picked; it stays in the daemon and never reaches the shell). After a pick the module and the menu run again.

### Environment and failure
- Each run gets `SPECTRA_PLUGIN=<name>` and runs in its own process group; stderr goes to the log.
- An exit with an error, a timeout or a stream that ends hides the entry and starts it again after 1, 5, 10, 30, 60 s; a stream that ran 60 s or a good interval run resets the count. After the fifth failure it stops: one notification, the red dot on Settings › Plugins. `spectra plugin restart <name>` starts it again.
- Waybar scripts: the JSON keys are Waybar's, so most `custom` scripts work unchanged. Waybar's config keys (`return-type`, `format`, `signal`) have no counterpart here: an unknown key is a config error.

### Nix
```nix
programs.spectra.shell.settings.bar = {
    entries = ["workspaces" "spacer" "custom:disk" "clock"];
    custom = [{ name = "disk"; exec = "${pkgs.my-disk}/bin/disk"; interval = 60; }];
};
```

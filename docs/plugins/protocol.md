# A running program's protocol (api 1)

A plugin's program in `running` mode (`[program] mode = "running"`) is a long-running program of yours that the daemon starts and talks to. It fills the bar entry and its popout (Spectra's standard ones, or its plugin's [look](look.md) draws its data), sends notifications and writes its own log. Use it when an interval program would start a command per click or poll; for a command that prints a line now and then, `interval` is simpler. The program part as a whole: [program.md](program.md); overview: [README.md](README.md).

## Transport: JSON lines on stdin and stdout

The daemon starts it (`sh -c <exec>` in the plugin's folder) in its own process group, with stdin, stdout and stderr piped:

- **stdout**: your messages, one JSON object per line.
- **stdin**: Spectra's messages, one JSON object per line. Read it; when it closes, exit.
- **stderr**: goes to the plugin's log (`$XDG_STATE_HOME/spectra/plugins/<name>.log`); its last line is the reason shown when the plugin exits.

Why stdio and not a socket: the daemon owns the plugin's whole life (start, backoff, stop, its group killed with it), there is no socket path to agree on, nobody else can connect and pretend to be the plugin, and any language that can print can be a plugin. The price: a plugin can't outlive a daemon restart (it is started again, and gets `welcome` again); keep state you need across restarts in your own files.

Environment: `SPECTRA_PLUGIN=<name>`, `SPECTRA_PLUGIN_API=1.1`, `SPECTRA_SETTINGS` (the settings as JSON), plus `env`.

## Versioning

`api` is `MAJOR.MINOR` (`1`, `"1"` and `"1.2"` are read). Spectra runs a plugin whose major it speaks and whose minor it has (this Spectra: `1.2`; 1.1 added `data` and `message`, 1.2 `commands`, `command` and `window`); otherwise the plugin is **Incompatible** (Settings says why, one notice; it is not restarted). A minor adds message types and fields; both sides **ignore unknown types and unknown fields**. A major bump changes or removes something.

## The handshake

1. The plugin's first message is `hello`; it has 10 s (else the run counts as a failure). Lines before it are logged and skipped.
   `{"type":"hello","name":"vpn","version":"0.1.0","api":"1"}`
   - `name`: informational (the config's name wins); `version`: yours, for the log; `api`: required.
   - optional `actions`: the clicks you answer (`click`, `right_click`, `middle_click`, `scroll_up`, `scroll_down`); default all. A right click you don't answer opens the popout.
2. Spectra answers `welcome`:
   `{"type":"welcome","api":"1.2","settings":{…},"sharing":false}`
   - `settings`: the plugin's `[plugins.<name>.settings]` table (declared settings checked, their defaults filled in: [places.md](places.md)).
   - `sharing`: a screen share is on now (the privacy hold or the sharing mode).
3. From here the plugin is **Running** (Settings, `spectra plugin list`). The bar entry appears with the first `state`.

## From the plugin

| type | fields | what happens |
|---|---|---|
| `state` | `text`, `alt`, `icon`, `tooltip`, `state` (`on`, `off`, `busy`, `warn`, `error`), `class`, `percentage`, `private`, `data` | the bar entry's value; the same keys as an interval program's line. `data`: anything, for the look (`plugin.data`). `private: true`: the shell hides text, tooltip and menu labels while sharing |
| `menu` | `rows`: `[{id, label, sub, icon, checked}]` | the popout's rows; send it whenever they change (or on `open`). The first `menu` makes a left click open the popout |
| `notify` | `summary`, `body` | a Spectra notification, titled `<name>: <summary>`; at most 3 a minute, more are dropped (logged) |
| `log` | `text` | a line in the plugin's log |
| `health` | `ok`, `reason` | `ok: false` shows `reason` as a warning in Settings while it keeps running; `ok: true` clears it |
| `commands` | `commands`: `[{id, name, description, icon, keywords, state}]` | its launcher commands (api 1.2), replacing the last ones: rows in the launcher's `>` and keybinds `spectra:plugin:<name>:<id>` |

## To the plugin

| type | fields | when |
|---|---|---|
| `welcome` | `api`, `settings`, `sharing` | after `hello` |
| `click` | `button`: `left`, `right`, `middle` | the bar entry was clicked |
| `scroll` | `direction`: `up`, `down` | the wheel on the entry |
| `open` | | its popout opened: a good moment for a fresh `menu` |
| `pick` | `id` | a menu row was picked (its `id`, never its index) |
| `message` | `data` | its look sent this (`plugin.send(data)`; api 1.1), or a `[[commands]]` with `send` was picked |
| `command` | `id` | one of its announced commands was picked or its keybind pressed (api 1.2) |
| `window` | `open` | its window was shown or closed (api 1.2) |
| `sharing` | `on` | a screen share started or ended |
| `settings` | `settings` | the settings changed without a restart (reserved: a config change restarts the plugin today) |
| `stop` | | the daemon stops or restarts it: exit soon. After 1 s (or at once on a restart) its process group gets SIGTERM |

## Running it

- Config: a folder's `plugin.toml` with `[program] exec = "…"` and `mode = "running"` (plus `env`, `on_demand`; [program.md](program.md)), or `[plugins.<name>] exec` alone (a program without a folder). `[plugins.<name>]`'s `exec`, `args`, `env` and `on_demand` go over the folder's.
- Placed by a `plugin:<name>` bar entry. Without `on_demand` it runs while enabled, placed or not (a plugin that only notifies); with `on_demand = true` only while an entry places it.
- Failure: an exit, a missing `hello`, or a start error hides the entry and restarts it after 1, 5, 10, 30, 60 s (a run of 60 s resets the count); then it stops: one notice with Open log, the red dot on Settings › Plugins. `spectra plugin restart <name>` or Settings' Restart starts it again.
- Privacy: Spectra never sends window titles or any other data than the above. `private` values are hidden by the shell while sharing; `sharing` lets a plugin withhold more itself.
- Nix: `programs.spectra.plugins.<name> = { package = pkgs.my-plugin; settings = {…}; }` (a package whose output is the plugin's folder), or `src`, or `exec`.

## Writing one

`spectra plugin schema` prints every message of both directions as JSON Schema, with these descriptions.


- sh: [`spectra-plugin.sh`](../examples/spectra-plugin.sh) (source it: `sp_hello`, `sp_state`, `sp_menu`, `sp_notify`, `sp_log`, `sp_type`, `sp_field`) and [`vpn-plugin.sh`](../examples/vpn-plugin.sh) (NetworkManager VPNs with `nmcli monitor`).
- Python: [`vpn-switch`](https://github.com/spectra-org/plugins/tree/master/vpn-switch) and [`disk-usage`](https://github.com/spectra-org/plugins/tree/master/disk-usage) (with a look) in the [examples repo](https://github.com/spectra-org/plugins), and the [counter](../examples/plugins/counter/counter).
- Any language: print one JSON object per line and flush; read lines from stdin; exit when stdin closes or on `stop`.
- A small Rust crate (`spectra-plugin`, the messages as types) would belong in the kit repo; not written yet.

# Process plugins

A process plugin is a long-running program of yours: the daemon starts it, talks to it in JSON lines on its stdin and stdout, and keeps it running. It fills a bar entry and its popout (the same as a command module's), sends notifications and writes its own log. Use it when a command module would start a command per click or poll, or when the plugin holds state, follows events or keeps a connection. Overview of the three kinds: [README.md](README.md); every message: [protocol.md](protocol.md).

## In five steps
A counter: a click adds one, the wheel counts up and down.

1. **Say hello, then answer messages.** `~/code/counter/counter` (executable; any language, Python here):
   ```python
   #!/usr/bin/env python3
   """A counter in the bar: a click adds one, the wheel counts up and down."""
   import json
   import sys


   def send(**message):
       print(json.dumps(message), flush=True)


   def show(count):
       send(type="state", text=str(count), icon="exposure_plus_1", state="on" if count else "off")


   send(type="hello", name="counter", version="0.1.0", api="1")
   count = 0
   for line in sys.stdin:
       message = json.loads(line)
       kind = message.get("type")
       if kind == "welcome":
           count = message["settings"].get("start", 0)
       elif kind == "click" and message["button"] == "left":
           count += 1
       elif kind == "scroll":
           count += 1 if message["direction"] == "up" else -1
       elif kind == "stop":
           break
       else:
           continue  # unknown types are ignored: newer Spectras may send more
       show(count)
   ```
   Flush after every line (`flush=True`): a buffered line never reaches Spectra.
2. **Try it by hand** (you are Spectra; type the second line):
   ```
   $ ~/code/counter/counter
   {"type": "hello", "name": "counter", "version": "0.1.0", "api": "1"}
   {"type":"welcome","api":"1.0","settings":{"start":3},"sharing":false}
   {"type": "state", "text": "3", "icon": "exposure_plus_1", "state": "on"}
   ```
3. **Place it** in `~/.config/spectra/config.toml`:
   ```toml
   [bar]
   entries = ["workspaces", "spacer", "plugin:counter", "clock"]

   [plugins.counter]
   exec = "/home/you/code/counter/counter"   # no ~ here: the program is started without a shell
   settings = { start = 3 }
   ```
   Save: the daemon starts it, the entry shows 3, a click makes it 4.
4. **Look:** `spectra plugin list` (Running, or why not); `~/.local/state/spectra/plugins/counter.log` has its stderr, a Python traceback included.
5. **After an edit:** `spectra plugin restart counter`.

Complete ones:
- **[`vpn-switch`](https://github.com/spectra-org/plugins/tree/master/vpn-switch)** (in the [examples repo](https://github.com/spectra-org/plugins)): a dummy VPN switch in one Python file: a menu of connections with ids, `pick`, a `busy` state while "connecting", a notification, `plugin.toml` in its folder, a Nix package.
- **[`vpn-plugin.sh`](../examples/vpn-plugin.sh)** (in this repo): NetworkManager's VPNs in sh, following `nmcli monitor`, with the sh helper [`spectra-plugin.sh`](../examples/spectra-plugin.sh) (`sp_hello`, `sp_state`, `sp_menu`, `sp_notify`, `sp_log`, `sp_type`, `sp_field`). Never run it against your real NetworkManager to try it: it brings connections up and down.

## A popout with rows
Send `menu` with rows; each row has an `id`, and a pick comes back as `pick {id}`:
```python
send(type="menu", rows=[
    {"id": "home", "label": "Home", "checked": active == "home"},
    {"id": "work", "label": "Work", "sub": "WireGuard", "icon": "work"},
])
```
The first `menu` makes a left click open the popout; `open` tells you it opened (a good moment for a fresh `menu`). Send `menu` again whenever the rows change.

## A folder with plugin.toml
Instead of `exec` in the config, a folder (`src`, or `~/.config/spectra/plugins/<name>/`) may carry its own manifest; `spectra plugin check <folder>` then checks it, the program included:
```toml
name = "vpn-switch"
version = "0.1.0"
api = "1"
kind = "process"

[process]
exec = "./vpn-switch"   # a path with / that isn't absolute is the folder's
# args, env, on_demand as in the config
```
The config's `exec` and `args` win over the manifest's; `env` is merged.

## Reference
- **`[plugins.<name>]`:** `exec` (a program, run without a shell: no pipes, no quotes and no `~`; an absolute path, a name on PATH, or a path with `/` relative to the plugin's folder), `args`, `env`, `settings` (handed over in `welcome`), `on_demand` (start only while a `plugin:<name>` entry places it; without it the plugin runs while enabled, placed or not), `enable`, `src`.
- **Environment:** `SPECTRA_PLUGIN=<name>`, `SPECTRA_PLUGIN_API=1.0`, plus `env`. Its own process group; the daemon's exit kills it.
- **The handshake:** `hello` within 10 s, with an `api` this Spectra has (1.0), else it counts as a failure or is Incompatible. Then `welcome {api, settings, sharing}`.
- **It sends** `state`, `menu`, `notify` (at most 3 a minute), `log`, `health`; **it gets** `click`, `scroll`, `open`, `pick`, `sharing`, `stop`. Fields and rules: [protocol.md](protocol.md).
- **Privacy:** `private: true` in a `state` hides its text, tooltip and menu labels while you share your screen; `sharing` messages let it withhold more itself. Spectra sends it nothing else (never window titles).
- **Failure:** an exit, a missing `hello` or a start error hides the entry and restarts it after 1, 5, 10, 30, 60 s (a run of 60 s resets the count); then it stops with one notification and the red dot on Settings › Plugins.
- **Nix:** `programs.spectra.plugins.<name> = { package = pkgs.my-plugin; on_demand = true; settings = { … }; };` (`meta.mainProgram` becomes `exec`), or `exec`, `args`, `env`. A package brings the program's interpreter and tools, so they need not be on your PATH (vpn-switch's `flake.nix` shows one).

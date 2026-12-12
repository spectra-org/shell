# spectra-connect-client

The Spectra daemon's side of the connect app ([connect](https://github.com/spectra-org/connect), decisions 170, 175): one client of the connect service among the CLI and the app's own window. It keeps the service running while the connect app is on, publishes the devices and their state as `state.connect`, and carries out the shell's `connect` messages (ping, find, send, run a command, ask a device to pair, answer a pairing request, open the window on a device and page).

## How it works now

- A daemon feature (`ConnectFeature` in `src/feature.rs`, listed in `crates/spectra/src/features.rs`): reads the connect config as the service does (`SPECTRA_CONNECT_CONFIG`, connect.toml, else `[connect]`), on where the app is installed unless the config sets `enable` (`spectra_servicekit::installed`). Off: it publishes `state.connect` with `enable = false` once and does nothing else.
- Connects to the service socket (`spectra-connect.sock`, `<SPECTRA_SOCKET>-connect` beside a test socket, else `connect/service.sock` in the state dir); none answers: starts `spectra-connect serve` (spawn or the systemd unit), backing off from 1 s to 60 s. A `bye` (`spectra-connect quit`) holds until a service answers again.
- Says `hello` with role `host`: the service sends devices and their state and refuses every SMS command; no message text or number passes through here.
- Mirrors `state` into `state.connect` (`ConnectInfo` in spectra-core): the listed paired devices in the `[connect] devices` order first (`listed`), then the rest by name; each with name, kind, reachable, paired, pairing, battery, network, the device's commands without their command lines, `can` (works now) and `has` (once in reach), and while away the service's last seen and last charge; plus `[connect.bar] look`, `[connect.menu] away` and `max_rows` for the shell. Publishes `Event::ConnectChanged { before, now }` for the rules.
- The shell's `{"type":"connect","op":…,"device":…,"arg":…}`: `ping`, `ring`, `share` (`arg` a path, made a `file://` URL, or a link; no `arg`: `send_pick`, the connect service opens the desktop's file chooser through the XDG portal and sends the picked files, answered by `sent`), `run` (`arg` the command's key or name), `pair`, `accept`, `reject` (also cancels ours), `unpair` (a device must be named), `refresh` go to the service with a `seq`; a `done` with an error, a refused argument or no service becomes a notice (`Event::Notice`). `messages` runs `spectra-connect messages [device]`, `open` `spectra-connect app open [device] [--page <arg>]` (the app's window; log `connect/app.log`).
- Rules (`src/kinds.rs`): triggers `connect.connected` (`true`: a first listed device comes in reach, `false`: the last goes; `{ device, is }`: that one) and `connect.battery` (`{ below, above, device }`: a device's charge crosses into the range, both readings known; `device` optional), conditions of the same names on the state. Their data: the device's name and charge.
- Replaces a service of another install, build or protocol version (108, by `exe` and `build` in its `hello`): `quit`, then started again at once; `Once` acts once per mismatch.
- History: decisions 170 and 175 (docs/decisions/).

## Files

- `src/lib.rs`: the loop (`run`), shell messages.
- `src/view.rs`: the service's state as `ConnectInfo` in the order, `ConnectChanged`.
- `src/command.rs`: a shell message as the service's command.
- `src/kinds.rs`: the rule triggers and conditions.
- `src/feature.rs`: the daemon feature, config, socket, spawn.
- `src/tests.rs`: mirroring, commands, notices, starts, quit hold, the kinds, against a fake service socket.

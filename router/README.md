# spectra-router

Router v2 (decisions 195, 196): the hub every node talks to. Nodes register, publish contract state, subscribe and send commands; the router keeps each contract's last state, routes commands only to declared needs and starts and stops the nodes. It runs inside the daemon beside protocol v1 (`docs/protocol.md`, "Protocol v2").

## How it works now
- **Nodes:** a folder with a `node.toml` (`name`, `provides`, `needs`, `process` = `daemon` | `own` | `qs` | `none` (only views), `always`, `restart` = `never` | `once` | `backoff`, `qml` for qs nodes (default `Node.qml`), `exec` for own ones, `config` for the part of config.toml config@1 shows it, default its own name). The registry reads `<dir>/<node>/node.toml` from `SPECTRA_NODES` (colon-separated) and then the package's `share/spectra/nodes`; the first dir wins a name, so a user's node replaces a shipped one of the same name.
- **Contracts:** `name@major`. The daemon knows their schemas (`Spec`: kind `single` | `many`, state, commands, events; the typed side is `contracts/`). A contract only named in node.toml files is routed without checks.
- **State:** a provider's first `publish` is its whole state, later ones patches (`src/patch.rs`: objects merge, everything else replaces; `null` is a value, keys are never removed). A subscriber gets a `snapshot`, then `patch`es; a slow one gets them merged (`src/outbox.rs`). `single`: the provider `[router] providers` picks, else the first by name; `many`: `{<node>: <state>}`, a leaving provider becomes `null`.
- **Absent:** no provider installed, not running, failed or not published yet: subscribers get `absent` with the reason, then a `snapshot` once it is there.
- **Commands:** only to contracts in the sender's `needs`; each gets one `result` (the provider's, `<provider> stopped`, or a timeout, 10 s unless `timeout_ms`). `many` contracts need `to`.
- **Args that stay with the sender:** an `args_held` command for a provider on the same connection is sent back with `args_of` and no args (the Wi-Fi password never reaches the daemon); elsewhere the router answers `send_args` (docs/protocol.md, v2). Observers get `called`, without args.
- **Events:** from the (chosen) provider to every subscriber.
- **Checks:** in debug builds (and tests) every state, command and event is validated against the contract's JSON Schema (`src/check.rs`); a bad state is refused and the provider gets an `error`.
- **Lifecycle:** wanted = the `always` nodes plus, transitively, the providers of what they need. Daemon nodes are started from the factories the daemon links (`crates/spectra/src/nodes.rs`), own nodes are spawned (`SPECTRA_NODE=<name>`, killed with the router), qs nodes are started by the qs host (`host` → `start {node, path}` / `stop`). A failed node follows `restart`; `failed` lasts until a config reload.
- **config@1:** the router's own `single`, scoped contract: each node sees its own section of config.toml.
- **views@1 (198):** the router's own `single` contract: every node's `[[views]]` (view@1) by id, `{views: {<id>: {node, dir, file, reads, fits, extras, fallback}}}` (`src/views.rs`); a second node's view of a taken id is left out, and the graph check refuses it.
- **Graph:** `graph` returns nodes, contracts (providers, chosen, consumers, live) and absent needs; `spectra graph [--json]`, `spectra graph watch <contract>`. The same report without a running router is `plan::graph(registry, specs)`; `plan::problems` is what the graph check refuses (contracts/README.md).

## Files
- `src/contract.rs` (ids, `Spec`, the `Contract` trait), `src/manifest.rs` (node.toml, `Registry`, node dirs), `src/wire.rs` (messages), `src/patch.rs`, `src/check.rs`, `src/outbox.rs`, `src/graph.rs` (the report and its text), `src/plan.rs` (who provides, who is wanted, the static graph and its problems; the hub uses the same rules).
- `src/hub/`: `mod.rs` (`Router`, `Conn`, `NodeHandle`), `state.rs` (the loop, peers), `deliver.rs` (snapshots, patches, absent), `commands.rs`, `life.rs` (lifecycle), `spawn.rs` (a daemon node's task, an own node's process), `report.rs` (the graph), `tests/` (by concern: `deliver.rs`, `commands.rs`, `life.rs`).

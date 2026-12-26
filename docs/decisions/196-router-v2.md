# 196 Router v2: nodes, contracts and node.toml, with wifi as the pilot
Status: accepted (you, 2026-12-26: "go, build 196 with agents") · Source: you (every choice below, the discussion of 2026-12-26 recorded in 195) + inferred (names, shapes, the steps)

**Decision:** the first step of 195. The daemon gets a **router** beside today's protocol v1: nodes register, publish contract state, subscribe and send commands. **Wifi** is the first node, in its two halves (a Quickshell adapter and its consumers); everything else stays on v1 until it moves, leaves first. All of it lives in the shell repo for now (`router/`, `contracts/`, `nodes/`).

**Terms:**
- **Node:** a folder with a `node.toml`; a Rust half (in the daemon, `process = "daemon"`, or its own process, `"own"`) and/or a QML half (in qs).
- **Contract:** `name@major` (`network@1`): a **state** (sent as patches), **commands** (each answered ok/error, with a timeout) and rare one-off **events**. Kind `single` (one provider, picked by config) or `many` (all providers, items tagged by node). Minors only add optional fields; a breaking change is `@2`, a provider may offer both.
- **Router:** one hub in the daemon. Keeps each contract's last state; a subscriber gets a snapshot, then patches; a slow one gets merged patches. Routes commands only to contracts in the sender's `needs`.

**node.toml:**
```toml
name = "network"
provides = ["network@1"]
needs = ["radios@1", "config@1"]
process = "qs"          # daemon | own | qs (a QML-only node lives in qs)
always = false          # start without a consumer (headless nodes)
restart = "never"       # never (default) | once | backoff
```

**Contracts in code:** Rust types with schemars in `contracts/<name>/` (state, commands, events, kind); the build generates the JSON Schema, typed QML objects (`Network { id: net }` → `net.state.current.name`, `net.connect(name, psk)`) and docs. Each contract also has a **fake** with named scenarios and a **suite** every provider must pass.

**Protocol:** JSON lines on the same socket, new message kinds beside v1: `register`, `subscribe`, `publish` (patch), `command` / `result`, `event`, `absent`. The JSON Schema validates messages in dev builds, tests and CI.

**Lifecycle:** need-driven. The layout (bar items, widgets, lock cards) makes the roots, `always = true` nodes start anyway, providers start when someone needs them and stop when nobody does. A missing or failed provider shows its consumers `absent`; they hide and come back on their own. A crash follows `restart` (default `never`: failed until a config reload). `config@1` is a contract: the router publishes each node's section of config.toml (apps keep their own files).

**Wifi pilot:**
- `contracts/network@1`: state `{present, enabled, hardware, connectivity, wired, scanning, current, networks[], failed}` (today's `Wifi.qml` view, which is already that shape); commands `set_enabled`, `scan`, `connect(name, psk)`, `disconnect(name)`, `forget(name)`; event `connection_failed`. Kind `single`.
- `contracts/radios@1`: from the Rust radios crate (rfkill soft/hard), a Rust node in the daemon.
- `nodes/network/`: QML-only adapter over Quickshell.Networking (today's `modules/network/Wifi.qml` moves there); the captive-portal link stays a QML action.
- Consumers switch to `Network {}`: the bar's wifi and status entries, the wifi panel and card, the settings wifi page and facts, the welcome facts.
- Fakes: `connected`, `no-wifi`, `disabled`, `scanning`, `wrong-password`; the gallery and probes use them instead of `Wifi.fake`.
- `spectra graph` (nodes, edges, providers, absent needs) and `spectra graph watch network@1`; the CI **graph check** (no cycles, no unknown contracts, no need without a provider, no command outside needs); the docs graph generated from node.toml files.

**Steps (each its own branch and check):** 1 router core + protocol + `spectra graph`, with Rust tests; 2 the contract crate, codegen (schema, QML, docs), fakes, suites; 3 `radios@1` and `network@1`, the adapter node; 4 the consumers move, `Wifi.qml` goes; 5 graph check and docs graph in `nix flake check`. v1 stays untouched throughout.

**Why:** the smallest real slice that proves every part of 195: a QML adapter over Quickshell, a Rust node, a `single` contract, commands with results, `absent`, fakes, codegen, and three kinds of consumer.

**Flaws:**
- Two protocols in the daemon until the migration ends.
- qs→qs data goes through the daemon; a daemon restart (`tools/dev --watch`) blanks wifi briefly (the snapshot restores it).
- A QML adapter node lives only as long as qs; daemon-side consumers of `network@1` see it `absent` before the shell starts.
- Codegen to QML is new tooling (typed objects from JSON Schema); its shape decides how pleasant every later node is.
- A node that needs a design's host (the bar) is still placed by today's bar config until hosts move.

**Open:**
- How a QML half registers (one qs connection for all QML nodes, or one per node).
- The `many` contract's first user (likely `indicator@1` for the bar, next after wifi).
- The exact generated QML API (property names, how commands return their result: a promise-like object or a callback).
- Where `spectra graph` reads static node.toml files from in an installed build.
- Supersedes nothing yet; 017 (IPC) gains v2 beside v1.

# 196 Router v2: nodes, contracts and node.toml, with wifi as the pilot
Status: done (you, 2026-12-26: "go, build 196 with agents"; live: "i think it works") · Source: you (every choice below, the discussion of 2026-12-26 recorded in 195) + inferred (names, shapes, the steps)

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

**Steps (each its own branch and check):** 1 router core + protocol + `spectra graph`, with Rust tests; 2 the contract crate, codegen (schema, QML, docs), fakes, suites; 3 `radios@1` and `network@1`, the adapter node; 4 the consumers move, `Wifi.qml` goes; 5 graph check and docs graph in `nix flake check`. v1 stays untouched throughout. **All five are done** on branch `router-v2` (2026-12-26); not yet tried live.

**Why:** the smallest real slice that proves every part of 195: a QML adapter over Quickshell, a Rust node, a `single` contract, commands with results, `absent`, fakes, codegen, and three kinds of consumer.

**Flaws:**
- Two protocols in the daemon until the migration ends.
- qs→qs data goes through the daemon; a daemon restart (`tools/dev --watch`) blanks wifi briefly (the snapshot restores it).
- A QML adapter node lives only as long as qs; daemon-side consumers of `network@1` see it `absent` before the shell starts.
- Codegen to QML is new tooling (typed objects from JSON Schema); its shape decides how pleasant every later node is.
- A node that needs a design's host (the bar) is still placed by today's bar config until hosts move.

**Settled while building steps 1–3 (inferred, 2026-12-26; overrule any):**
- **One qs connection for all QML nodes:** the shell's qs opens one v2 connection (`shell/core/Router.qml`), says `router` (no v1 pushes on it) and `host` (it starts the qs nodes), and registers every QML node on it; each message names its node. One connection, one reconnect, one place that loads node files. A node that crashes qs takes the others with it (they share the process anyway).
- **Commands return a Promise** of `{ok, value, error}` that never rejects (fire-and-forget calls stay safe; no unhandled rejections); the object also emits `failed(command, error)`. Provider side: a signal per command `<name>Requested(args…, reply)`, answered with `fail(reply, error)`, or `hold(reply)` then `ok(reply, value)`; unanswered means ok.
- **QML API:** consumer `Network { id: net }` → `net.state` (the provider's state, `empty` while absent), `net.absent`, `net.reason`, camelCase functions per command, a signal per event, `fake: "<scenario>"` for the gallery and probes; `node` defaults to `shell`. Provider `NetworkProvider { node; state }` binds the whole state; it goes out once per event-loop turn and the router forwards only the diff.
- **QML nodes import `Spectra.Contracts`** (`shell/contracts/import`, on `QML_IMPORT_PATH`, re-importing `qs.contracts`) as plugins import `Spectra`: a relative `file://` import would load second copies of the types and of the `Router` singleton.
- **The node dirs:** `SPECTRA_NODES` (colon-separated; tools/dev sets the repo's `nodes/`), then the package's `share/spectra/nodes` beside the binary (the package copies `nodes/` there); the first dir wins a name, so a user's node replaces a shipped one. The later Nix list (`spectra.nodes = [ … ]`) builds such a dir.
- **The shell's modules are one node, `shell`** (`nodes/shell`, `always`, needs `network@1` and `radios@1`) until each becomes a node: they need an identity for the needs check, and it is the root that starts what they use.
- **Patches:** objects merge, everything else replaces, `null` is a value (keys are never removed); unlike RFC 7386, which would delete keys on null.
- **`[router] providers`** picks a `single` contract's provider (else the first by name); a picked node that is missing means absent, not a fallback.
- **`radios@1` reads rfkill itself** through the radios feature's port (a second read-only watch) rather than bridging `state.radios`: the bus does not replay, so a need-driven node started later would miss the last value. Airplane mode stays the feature's; it is not in `radios@1` yet.
- **Schema checks** are a small validator for what schemars writes (`router/src/check.rs`), not a JSON Schema crate.

**Settled while building steps 4 and 5 (inferred, 2026-12-26; overrule any):**
- **Gallery and probes pin a state** (`Router.pinned`): the panels own their `Network {}`, so a page cannot set `fake` on them; pinned, commands change nothing, as with the old `Wifi.fake`.
- **More fakes:** `weak`, `connecting`, `limited`, `eth`, `offline` (on, not connected), `forget`, `air`.
- **The graph check is a Rust test** in the `workspace-tests` flake check, not a check of its own (it needs the daemon's factory list). "Commands outside needs" is checked as far as QML text says: a `Network {}` or `NetworkProvider {}` its node.toml does not declare.
- **Before the first snapshot wifi is absent** (no glyph, no welcome step): the node starts with the shell, then publishes.

**Commands inside qs (you, 2026-12-26: "Deliver inside qs"):** when a command's consumer and provider both sit on the shared qs connection, its args never leave qs, so the Wi-Fi password never reaches the daemon (166). The daemon still learns that the command happened (contract, name, sender, provider) and checks `needs`: qs sends it without args (`args_held`), the router sends it back by reference (`args_of`) or asks for the args (`send_args`) when the provider is elsewhere. Asking costs a command to the daemon or another process one extra round trip; qs never has to know which provider was picked (docs/protocol.md, v2).

**Open:**
- The `many` contract's first user (likely `indicator@1` for the bar, next after wifi).
- A daemon node can only be started by this binary (factories in `crates/spectra/src/nodes.rs`); a `process = "daemon"` node.toml without one is `failed` ("not linked").
- `own` nodes: spawned with `SPECTRA_NODE`, killed with the router; no sandboxing, and any local client may register as any non-daemon node (the socket is the user's own, as v1).
- Supersedes nothing yet; 017 (IPC) gains v2 beside v1.

# 195 Spectra as a graph of nodes (a DAG over one router), reached gradually
Status: proposed (draft for discussion) · Source: you (the DAG idea, "rewrite it into this new style making it more repos", "smarter to gradually do it", users build components "in the same shape" and recompile) + inferred (the loading model, the contracts, the path)

**Decision:** Spectra becomes a directed acyclic graph of **nodes** over one **router**. The router only routes events (up) and commands (down) and runs the nodes' lifecycle; every feature is a node that names its parents. We get there by wrapping today's features one at a time, never by a big-bang rewrite.

**Node kinds:**
- **Backend:** talks to one outside system (Hyprland, PipeWire, NetworkManager, MPRIS, fprintd…) and offers its data through a contract. Swappable: `wifi` over NetworkManager or iwd, same contract.
- **Service node:** derives state from other nodes, no outside system (modes, privacy, monitor roles).
- **Host/surface:** offers slots that take contracts (the bar takes `indicator` items, the launcher `list` providers, the OSD `level`s).
- **Component (glue):** has several parents, e.g. wifi backend + bar. Only needed when a generic contract can't express it; most pairings are automatic (any `indicator` fits any slot that takes one).

**Contracts** are the real API: one schema (WIT or a Rust protocol crate with generated Rust/QML/JSON types), versioned. A node manifest is only `name`, `provides`, `needs`. What data may leave a process (009, the music, vault and Nextcloud rules) is simply what a contract carries: `compositor@1` has no titles.

**Layers (from today's functionality, inferred):** router → backends (compositor, surfaces, audio, media, network, bluetooth, radios, power, brightness, auth, keyring, notify-server, tray, polkit, portal, system, weather, capture, clock, scopes) → services (detect, modes, privacy, theme, monitors, notifications, idle policy, accounts) → app domains (music, calendar, home, vault, files, connect, nextcloud, mail, contacts) → hosts (bar + popouts, launcher, popups, history, OSD, lock, widget layer/docks, overlays, window host, background). Host contracts: `indicator`, `rows`, `level`, `card`, `page`, `window`.

**Quickshell stays (you: "id like to not remake what quickshell already implements"):** its NetworkManager, BlueZ, PipeWire, tray, MPRIS, PAM and polkit become thin QML **adapter nodes** publishing our contracts; nothing else sees Quickshell, so a Rust backend could replace one later. They exist while qs runs, so the router spans processes (daemon, qs, apps) from the start.

**Privacy is one node like any other (you: "its just one thing / backend that the apps/components can use"):** a service node providing `privacy@1`: situation events (sharing, locked; more later) and the groups your config hides (`music = off` → never hidden). A component that cares needs `privacy@1` and decides itself (hide, "busy", ignore); the rest never know it exists. Nothing in the router or the manifests is about privacy.

**Repos (you: "not too many repos right now", one per node "in the end"):** a few grouped repos first (e.g. hardware, desktop, session, one per app); a node moves out once its contract is stable enough that its repo never needs a change.

**Loading (recommended, a hybrid):**
- First-party Rust nodes: **linked statically**, Nix chooses the set and builds one binary ("recompile it"). Type-safe, fast, no ABI.
- User and third-party nodes: **own process over the router protocol** (any language, a crash kills only that node; today's apps and program plugins already work so).
- Frontends: **QML**, loaded at runtime against the same contracts (no compile).
- **Rejected:** `.so`/dll plugins (no stable Rust ABI, unsafe, a crash takes the host). **Later maybe:** WASM components (wasmtime + WIT) for sandboxed third-party logic in-process.

**Path:**
1. The router and the first contracts in core (protocol v2, beside v1); its own decision.
2. Wrap features as nodes one by one behind adapters; the old paths keep working.
3. A node moves to its own repo once its contract is stable.
4. When everything is a node, remove the feature/module plumbing (023's modular monolith ends).

**Why:** today's units are already a rough graph (features, QML modules, designs, app sockets, plugins) but the edges are implicit and differ per kind; explicit edges and one contract language make it easier to manage, to split into repos, to swap backends, to enforce privacy, and to let users add nodes of the same shape.

**Flaws:**
- A long migration with two systems side by side; protocol v2 beside v1 for a while.
- More repos and contracts = more version bumps (the kit-bump pain, multiplied); needs the CI auto-bump (190) first or alongside.
- Rust and QML split: a node that needs both is two halves joined by a contract.
- Contract design up front is hard to get right; a wrong one costs a breaking change across repos.
- Out-of-process nodes cost serialization and processes (fine at desktop event rates, not for per-frame data).

**Open:**
- The schema language (WIT vs Rust types + codegen vs JSON Schema).
- Missing parent: the node degrades (stays loaded, shows nothing) or refuses to start.
- Versioning rule across repos (semver per contract? negotiation in `hello`?).
- Graph declared where: Nix only, or Nix + a runtime config for user nodes.
- Can a user node be a parent (a backend others build on), or only a leaf.
- The node, service and contract list for today's functionality (next step of this discussion).
- Supersedes, once done: 023 (modular monolith), parts of 017 (IPC), 184 (plugins become nodes).

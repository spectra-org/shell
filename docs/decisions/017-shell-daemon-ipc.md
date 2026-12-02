# 017 Shell ↔ daemon IPC
Status: accepted · Source: you + spike (Quickshell 0.3.2)

**Decision:** Unix socket + JSON lines. The daemon owns the socket at `$XDG_RUNTIME_DIR/spectra.sock`.
- **Shell:** `Quickshell.Io` `Socket` (`path`, `connected`, `write()`) + `SplitParser` (one JSON message per line). Both exist.
- **CLI:** `spectra <cmd>` talks to the same socket. One protocol, two clients.
- **Messages (as built, v1):** daemon → client `hello`, `state` (full snapshot on connect and on every change), `error`; client → daemon `mode`. Contract: `docs/protocol.md`.

**Why:**
- Quickshell has **no generic D-Bus client**, only fixed service modules (Mpris, Notifications…), so D-Bus is out.
- State files would be one-way only.
- `socat` makes it trivial to debug.

**Spike findings:**
- Quickshell also has `IpcHandler` (`qs ipc call`), but it's CLI → *shell*. We need daemon-owned state, so don't use it for core. Fine for pure-UI commands (open launcher).
- A full `state` snapshot on connect = the shell can restart without losing anything (024 "done when").

**Flaws:**
- The message list is a contract → `docs/protocol.md` (done).
- Shell must handle "daemon not running" (retry + show disconnected state), and vice versa.
- Need a version field in the first message, to catch shell/daemon mismatch (007).
- **Versioning rule (029):** additive fields → same version; breaking changes → bump.

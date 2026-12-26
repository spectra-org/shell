pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// The shell's link to the router (protocol v2, docs/protocol.md, 196): one
// connection for every QML node and consumer in this qs, which also hosts
// the qs nodes (loads them on `start`, unloads them on `stop`). Connects
// only after start() (shell.qml); the gallery and probes use fakes.
Singleton {
    id: root

    // The shell's own modules consume as this node until they are nodes.
    readonly property string shellNode: "shell"
    property bool running: false
    // contract -> the state every client of it shows instead (gallery,
    // probes): commands answer ok and change nothing. Assign, never mutate.
    property var pinned: ({})
    property var sock: null
    readonly property bool connected: sock !== null && sock.connected

    // node -> true once the router confirmed it.
    property var registered: ({})
    // node -> its loaded root object (nodes this host started).
    property var loaded: ({})
    // node -> its QML file, as the router named it in `start`.
    property var paths: ({})
    // "node|contract" -> [ContractClient] and its last state.
    property var clients: ({})
    property var states: ({})
    // "node|contract" -> ContractProvider.
    property var providers: ({})
    // Command id -> resolve; reply id -> {node, id}; held replies.
    property var pending: ({})
    // Command id -> the command with its args, which stay here when its
    // provider is in this qs too (a Wi-Fi password never reaches the daemon).
    property var kept: ({})
    property var replies: ({})
    property var held: ({})
    property int nextId: 1

    function start(): void {
        running = true;
        factory.active = true;
    }

    // A file a node ships (a popout), relative to its folder: where the
    // router started it from, else the first SPECTRA_NODES dir, else the
    // package's nodes beside the shell.
    function nodeFile(node: string, rel: string): string {
        const p = paths[node];
        const dir = p ? p.slice(0, p.lastIndexOf("/")) : ((Quickshell.env("SPECTRA_NODES") || "").split(":")[0] || Quickshell.shellDir + "/../nodes") + "/" + node;
        return "file://" + dir + "/" + rel;
    }

    function key(node: string, contract: string): string {
        return node + "|" + contract;
    }

    function send(obj: var): void {
        if (!connected)
            return;
        sock.write(JSON.stringify(obj) + "\n");
        sock.flush();
    }

    // The router's patch: objects merge, the rest replaces (router/src/patch.rs).
    function merge(target: var, patch: var): void {
        for (const k in patch) {
            const p = patch[k];
            const t = target[k];
            if (p !== null && typeof p === "object" && !Array.isArray(p) && t !== null && typeof t === "object" && !Array.isArray(t))
                merge(t, p);
            else
                target[k] = p;
        }
    }

    function socketPath(): string {
        return Quickshell.env("SPECTRA_SOCKET") || Quickshell.env("XDG_RUNTIME_DIR") + "/spectra.sock";
    }

    function onUp(): void {
        registered = {};
        shellObserver = false;
        send({
            type: "router"
        });
        send({
            type: "host",
            process: "qs"
        });
        register(shellNode);
        for (const n in loaded)
            register(n);
    }

    function onDown(): void {
        registered = {};
        for (const id in pending)
            pending[id]({
                ok: false,
                error: "the daemon went away"
            });
        pending = {};
        kept = {};
        for (const k in clients)
            setAbsent(k, "the daemon went away");
    }

    function register(node: string): void {
        send({
            type: "register",
            node: node
        });
    }

    // A client subscribes as its node once the router confirmed the node.
    // The shell's modules without a shell node.toml (an older nodes dir)
    // still get state as an observer, but no commands.
    property bool shellObserver: false

    function subscribe(k: string): void {
        const [node, contract] = k.split("|");
        const msg = {
            type: "subscribe",
            contract: contract
        };
        if (registered[node])
            msg.node = node;
        else if (!(node === shellNode && shellObserver))
            return;
        send(msg);
    }

    function addClient(c: var): void {
        const k = key(c.node, c.contract);
        const list = clients[k] ?? [];
        list.push(c);
        clients[k] = list;
        // A panel opened later starts with what the others already have.
        if (k in states) {
            c.live = JSON.parse(JSON.stringify(states[k]));
            c.absent = false;
            c.reason = "";
        }
        if (list.length === 1)
            subscribe(k);
    }

    function removeClient(c: var): void {
        const k = key(c.node, c.contract);
        clients[k] = (clients[k] ?? []).filter(x => x !== c);
    }

    function addProvider(p: var): void {
        providers[key(p.node, p.contract)] = p;
        if (registered[p.node])
            p.push();
    }

    function removeProvider(p: var): void {
        const k = key(p.node, p.contract);
        if (providers[k] === p)
            delete providers[k];
    }

    // `to`: the provider of a `many` contract (else "").
    function command(node: string, contract: string, name: string, args: var, to: string): var {
        return new Promise(resolve => {
            if (!connected)
                return resolve({
                    ok: false,
                    error: "the daemon is not running"
                });
            const id = nextId++;
            pending[id] = resolve;
            kept[id] = {
                type: "command",
                node: node,
                contract: contract,
                id: id,
                name: name,
                args: args
            };
            if (to)
                kept[id].to = to;
            // Without the args: the router checks the needs and says where
            // the command goes.
            send(Object.assign({}, kept[id], {
                args: undefined,
                args_held: true
            }));
        });
    }

    function publish(node: string, contract: string, state: var): void {
        if (registered[node])
            send({
                type: "publish",
                node: node,
                contract: contract,
                patch: state
            });
    }

    function event(node: string, contract: string, name: string, data: var): void {
        send({
            type: "event",
            node: node,
            contract: contract,
            name: name,
            data: data
        });
    }

    function answer(reply: int, ok: bool, value: var, error: string): void {
        const r = replies[reply];
        if (!r)
            return;
        delete replies[reply];
        delete held[reply];
        const msg = {
            type: "result",
            node: r.node,
            id: r.id,
            ok: ok
        };
        if (ok && value !== undefined && value !== null)
            msg.value = value;
        if (!ok)
            msg.error = error;
        send(msg);
    }

    function setLive(k: string, state: var): void {
        states[k] = state;
        for (const c of clients[k] ?? []) {
            c.live = JSON.parse(JSON.stringify(state));
            c.absent = false;
            c.reason = "";
        }
    }

    function setAbsent(k: string, reason: string): void {
        delete states[k];
        for (const c of clients[k] ?? []) {
            c.absent = true;
            c.reason = reason;
        }
    }

    function handle(line: string): void {
        let m;
        try {
            m = JSON.parse(line);
        } catch (e) {
            return;
        }
        const k = key(m.node ?? shellNode, m.contract ?? "");
        switch (m.type) {
        case "registered":
            registered[m.node] = true;
            for (const pk in providers)
                if (pk.startsWith(m.node + "|"))
                    providers[pk].push();
            for (const ck in clients)
                if (ck.startsWith(m.node + "|"))
                    subscribe(ck);
            break;
        case "snapshot":
            setLive(k, m.state);
            break;
        case "patch":
            if (k in states) {
                merge(states[k], m.patch);
                setLive(k, states[k]);
            }
            break;
        case "absent":
            setAbsent(k, m.reason);
            break;
        case "event":
            for (const c of clients[k] ?? [])
                c.received(m.name, m.data ?? {});
            break;
        case "send_args":
            if (kept[m.id])
                send(kept[m.id]);
            delete kept[m.id];
            break;
        case "result":
            delete kept[m.id];
            settle(m);
            break;
        case "command":
            runCommand(m);
            break;
        case "start":
            host.load(m.node, m.path ?? "");
            break;
        case "stop":
            host.unload(m.node);
            break;
        case "error":
            if (m.message === "no node.toml for node " + shellNode) {
                shellObserver = true;
                for (const ck in clients)
                    if (ck.startsWith(shellNode + "|"))
                        subscribe(ck);
            }
            console.warn("spectra: router: " + m.message);
            break;
        }
    }

    // Never `pending[id]?.(m)`: V4 drops (or crashes on) an optional call of a
    // Promise's resolve function, and the command's Promise never settles.
    function settle(m: var): void {
        const resolve = pending[m.id];
        delete pending[m.id];
        if (resolve)
            resolve(m);
    }

    function runCommand(m: var): void {
        const p = providers[key(m.node, m.contract)];
        let args = m.args;
        if (m.args_of !== undefined && m.args_of !== null) {
            args = kept[m.args_of]?.args;
            delete kept[m.args_of];
        }
        const reply = nextId++;
        replies[reply] = {
            node: m.node,
            id: m.id
        };
        if (!p)
            return answer(reply, false, null, m.node + " does not provide " + m.contract + " here");
        p.command(m.name, args ?? {}, reply);
        if (!held[reply])
            answer(reply, true, null, "");
    }

    RouterHost {
        id: host
        router: root
    }

    // A failed connect never resets a Socket: every retry gets a fresh one
    // (as core/Daemon.qml).
    Instantiator {
        id: factory
        active: false
        model: 1

        delegate: Socket {
            path: root.socketPath()
            connected: true
            parser: SplitParser {
                onRead: data => root.handle(data)
            }
            onConnectedChanged: {
                if (connected) {
                    root.sock = this;
                    root.onUp();
                } else {
                    root.onDown();
                }
            }
            onError: root.onDown()
        }

        onObjectAdded: (index, object) => root.sock = object
        onObjectRemoved: (index, object) => {
            if (root.sock === object)
                root.sock = null;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.running && !root.connected
        onTriggered: {
            factory.active = false;
            factory.active = true;
        }
    }
}

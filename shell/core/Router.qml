pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "router"

// The shell's link to the router (protocol v2, docs/protocol.md, 196): one
// connection for every QML node and consumer in this qs, which also hosts
// the qs nodes (loads them on `start`, unloads them on `stop`). Connects
// only after start() (shell.qml); the gallery and probes use fakes. The
// parts: router/ (the connection, the clients and providers, the commands).
Singleton {
    id: root

    // The shell's own modules consume as this node until they are nodes.
    readonly property string shellNode: "shell"
    // contract -> the state every client of it shows instead (gallery,
    // probes): commands answer ok and change nothing. Assign, never mutate.
    property var pinned: ({})
    property alias running: link.running
    property alias sock: link.sock
    readonly property bool connected: link.connected

    // node -> its loaded root object (nodes this host started).
    property var loaded: ({})
    // node -> its QML file, as the router named it in `start`.
    property var paths: ({})
    property alias registered: book.registered
    property alias held: commands.held

    function start(): void {
        link.start();
    }

    // Where the shipped nodes are: the first SPECTRA_NODES dir, else the
    // package's beside the shell.
    function nodesDir(): string {
        return (Quickshell.env("SPECTRA_NODES") || "").split(":")[0] || Quickshell.shellDir + "/../nodes";
    }

    // A file a node ships (a popout), relative to its folder: where the
    // router started it from, else in nodesDir().
    function nodeFile(node: string, rel: string): string {
        const p = paths[node];
        const dir = p ? p.slice(0, p.lastIndexOf("/")) : nodesDir() + "/" + node;
        return "file://" + dir + "/" + rel;
    }

    function send(obj: var): void {
        link.send(obj);
    }

    function register(node: string): void {
        send({
            type: "register",
            node: node
        });
    }

    function merge(target: var, patch: var): void {
        book.merge(target, patch);
    }

    function addClient(c: var): void {
        book.addClient(c);
    }

    function removeClient(c: var): void {
        book.removeClient(c);
    }

    function addProvider(p: var): void {
        book.addProvider(p);
    }

    function removeProvider(p: var): void {
        book.removeProvider(p);
    }

    function command(node: string, contract: string, name: string, args: var, to: string): var {
        return commands.command(node, contract, name, args, to);
    }

    function answer(reply: int, ok: bool, value: var, error: string): void {
        commands.answer(reply, ok, value, error);
    }

    function publish(node: string, contract: string, state: var): void {
        if (book.registered[node])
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

    function onUp(): void {
        book.registered = {};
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
        book.registered = {};
        commands.fail("the daemon went away");
        book.setAllAbsent("the daemon went away");
    }

    function handle(line: string): void {
        let m;
        try {
            m = JSON.parse(line);
        } catch (e) {
            return;
        }
        const k = book.key(m.node ?? shellNode, m.contract ?? "");
        switch (m.type) {
        case "registered":
            book.confirm(m.node);
            break;
        case "snapshot":
            book.setLive(k, m.state);
            break;
        case "patch":
            book.patchLive(k, m.patch);
            break;
        case "absent":
            book.setAbsent(k, m.reason);
            break;
        case "event":
            book.received(k, m.name, m.data ?? {});
            break;
        case "send_args":
            commands.sendArgs(m.id);
            break;
        case "result":
            commands.settle(m);
            break;
        case "command":
            commands.run(m);
            break;
        case "start":
            host.load(m.node, m.path ?? "");
            break;
        case "stop":
            host.unload(m.node);
            break;
        case "error":
            console.warn("spectra: router: " + m.message);
            break;
        }
    }

    RouterLink {
        id: link
        onUp: root.onUp()
        onDown: root.onDown()
        onLine: data => root.handle(data)
    }

    RouterBook {
        id: book
        link: link
    }

    RouterCommands {
        id: commands
        link: link
        book: book
    }

    RouterHost {
        id: host
        router: root
    }
}

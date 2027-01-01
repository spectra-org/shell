import QtQuick

// Who consumes and provides what in this qs: the nodes the router confirmed,
// the ContractClients with their last state, and the ContractProviders.
QtObject {
    id: root

    // The RouterLink it subscribes through.
    required property var link

    // node -> true once the router confirmed it.
    property var registered: ({})
    // "node|contract" -> [ContractClient] and its last state.
    property var clients: ({})
    property var states: ({})
    // "node|contract" -> ContractProvider.
    property var providers: ({})

    function key(node: string, contract: string): string {
        return node + "|" + contract;
    }

    function keysOf(map: var, node: string): var {
        return Object.keys(map).filter(k => k.startsWith(node + "|"));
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

    // A client subscribes as its node once the router confirmed the node.
    function subscribe(k: string): void {
        const [node, contract] = k.split("|");
        if (registered[node])
            link.send({
                type: "subscribe",
                contract: contract,
                node: node
            });
    }

    function confirm(node: string): void {
        registered[node] = true;
        for (const k of keysOf(providers, node))
            providers[k].push();
        for (const k of keysOf(clients, node))
            subscribe(k);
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

    function setLive(k: string, state: var): void {
        states[k] = state;
        for (const c of clients[k] ?? []) {
            c.live = JSON.parse(JSON.stringify(state));
            c.absent = false;
            c.reason = "";
        }
    }

    function patchLive(k: string, patch: var): void {
        if (k in states) {
            merge(states[k], patch);
            setLive(k, states[k]);
        }
    }

    function setAbsent(k: string, reason: string): void {
        delete states[k];
        for (const c of clients[k] ?? []) {
            c.absent = true;
            c.reason = reason;
        }
    }

    function setAllAbsent(reason: string): void {
        for (const k in clients)
            setAbsent(k, reason);
    }

    function received(k: string, name: string, data: var): void {
        for (const c of clients[k] ?? [])
            c.received(name, data);
    }
}

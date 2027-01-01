import QtQuick

// The commands in flight: those this qs sent and waits for, and those the
// router gave one of its providers to answer.
QtObject {
    id: root

    required property var link
    required property var book

    // Command id -> resolve; reply id -> {node, id}; held replies.
    property var pending: ({})
    // Command id -> the command with its args, which stay here when its
    // provider is in this qs too (a Wi-Fi password never reaches the daemon).
    property var kept: ({})
    property var replies: ({})
    property var held: ({})
    property int nextId: 1

    // `to`: the provider of a `many` contract (else "").
    function command(node: string, contract: string, name: string, args: var, to: string): var {
        return new Promise(resolve => {
            if (!link.connected)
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
            link.send(Object.assign({}, kept[id], {
                args: undefined,
                args_held: true
            }));
        });
    }

    function sendArgs(id: int): void {
        if (kept[id])
            link.send(kept[id]);
        delete kept[id];
    }

    // Never `pending[id]?.(m)`: V4 drops (or crashes on) an optional call of a
    // Promise's resolve function, and the command's Promise never settles.
    function settle(m: var): void {
        delete kept[m.id];
        const resolve = pending[m.id];
        delete pending[m.id];
        if (resolve)
            resolve(m);
    }

    // The link is gone: every command waiting for an answer fails.
    function fail(error: string): void {
        for (const id in pending)
            pending[id]({
                ok: false,
                error: error
            });
        pending = {};
        kept = {};
    }

    function run(m: var): void {
        const p = book.providers[book.key(m.node, m.contract)];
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
        link.send(msg);
    }
}

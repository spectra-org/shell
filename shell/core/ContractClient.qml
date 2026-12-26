import QtQuick

// A consumer of one contract through the router (196); the generated
// `shell/contracts/<Name>.qml` adds the typed commands and events. With
// `fake` set (a scenario name) it never talks to the router: the state,
// the answers and the events come from that scenario. A pinned contract
// (Router.pinned) is a fixed state for every client of it.
QtObject {
    id: root

    property string contract: ""
    // The node consuming it; the shell's modules are the node "shell".
    property string node: Router.shellNode
    property string fake: ""
    // Set by the generated type: the state while absent, the fakes.
    property var empty: ({})
    property var scenarios: ({})

    // Set by Router.
    property var live: null
    property bool absent: true
    property string reason: "not connected"

    property var fakeState: null
    readonly property var pinned: Router.pinned[contract] ?? null
    readonly property var state: pinned ?? (fake !== "" ? (fakeState ?? scenarios[fake]?.state ?? empty) : (live ?? empty))

    // An event: (name, data). The generated type turns it into its signals.
    signal received(string name, var data)
    // A command answered with an error.
    signal failed(string command, string error)

    onFakeChanged: fakeState = null

    // Runs a command; a Promise of {ok, value, error} that never rejects.
    function call(name: string, args: var): var {
        const p = pinned !== null ? Promise.resolve({
            ok: true
        }) : fake !== "" ? fakeCall(name) : Router.command(node, contract, name, args);
        p.then(r => {
            if (!r.ok)
                root.failed(name, r.error ?? "");
        });
        return p;
    }

    function fakeCall(name: string): var {
        const r = scenarios[fake]?.on?.[name] ?? {};
        if (r.patch) {
            const s = JSON.parse(JSON.stringify(state));
            Router.merge(s, r.patch);
            fakeState = s;
        }
        if (r.event)
            received(r.event.name, r.event.data ?? {});
        return Promise.resolve(r.result ?? {
            ok: true
        });
    }

    Component.onCompleted: Router.addClient(root)
    Component.onDestruction: Router.removeClient(root)
}

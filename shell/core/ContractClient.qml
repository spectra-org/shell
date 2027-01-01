import QtQuick

// A consumer of one contract through the router (196); the generated
// `shell/contracts/<Name>.qml` adds the typed commands and events. With
// `fake` set (a scenario name) it never talks to the router: the state,
// the answers and the events come from that scenario (ContractFakes, filled
// by the gallery and probes only). A pinned contract (Router.pinned) is a
// fixed state for every client of it without a fake; one created for a
// case (ContractFakes.creating) has its own.
QtObject {
    id: root

    property string contract: ""
    // The node consuming it; the shell's modules are the node "shell".
    property string node: Router.shellNode
    property string fake: ""
    // Set by the generated type: the state while absent.
    property var empty: ({})
    readonly property var scenarios: ContractFakes.scenarios[contract] ?? ({})
    // A `many` contract: the state is {<node>: <its state>} (a scenario shows
    // as the node "fake") and commands name their provider.
    property bool many: false

    // Set by Router.
    property var live: null
    property bool absent: true
    property string reason: "not connected"

    property var fakeState: null
    // Read once, as it is created: `creating` never signals a change.
    readonly property var casePin: ContractFakes.creating[contract] ?? null
    readonly property var pinned: casePin ?? Router.pinned[contract] ?? null
    readonly property var fakeView: fakeState ?? scenarios[fake]?.state ?? empty
    // Its own fake wins over a pin (a gallery bar with its own case).
    readonly property var state: fake !== "" ? (many ? {
            fake: fakeView
        } : fakeView) : (pinned ?? live ?? (many ? {} : empty))

    // An event: (name, data). The generated type turns it into its signals.
    signal received(string name, var data)
    // A command answered with an error.
    signal failed(string command, string error)

    onFakeChanged: fakeState = null

    // Runs a command; a Promise of {ok, value, error} that never rejects.
    function call(name: string, args: var, to: var): var {
        const p = fake !== "" ? fakeCall(name) : pinned !== null ? Promise.resolve({
            ok: true
        }) : Router.command(node, contract, name, args, to ?? "");
        p.then(r => {
            if (!r.ok)
                root.failed(name, r.error ?? "");
        });
        return p;
    }

    function fakeCall(name: string): var {
        const r = scenarios[fake]?.on?.[name] ?? {};
        if (r.patch) {
            const s = JSON.parse(JSON.stringify(fakeView));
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

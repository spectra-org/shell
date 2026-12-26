import QtQuick

// A node's side of a contract it provides (196); the generated
// `shell/contracts/<Name>Provider.qml` adds a typed signal per command and
// a function per event. The node binds `state` (the whole state): each
// change goes to the router once per event-loop turn, which sends
// consumers only what changed.
QtObject {
    id: root

    property string contract: ""
    property string node: ""
    property var state: null

    // A command: answer with ok(reply, value) or fail(reply, error), or
    // hold(reply) and answer later; unanswered it is ok.
    signal command(string name, var data, int reply)

    onStateChanged: Qt.callLater(root.push)

    function push(): void {
        if (state !== null && node !== "")
            Router.publish(node, contract, state);
    }

    function send(name: string, data: var): void {
        Router.event(node, contract, name, data);
    }

    function ok(reply: int, value: var): void {
        Router.answer(reply, true, value, "");
    }

    function fail(reply: int, error: string): void {
        Router.answer(reply, false, null, error);
    }

    function hold(reply: int): void {
        Router.held[reply] = true;
    }

    Component.onCompleted: Router.addProvider(root)
    Component.onDestruction: Router.removeProvider(root)
}

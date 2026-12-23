import Quickshell
import QtQuick

// Whether the lock views are done with their lock-in: the lock is reported
// to the daemon only then, so a sleep waits for the whole lock. A view
// registers itself (add/remove) and calls note() when its `lockingIn`
// changes; the count is taken after the event, so a view going from waiting
// to its motion never reads as settled in between. `start()` at each lock:
// after `cap` ms it counts as settled anyway. Data only.
Scope {
    id: root

    property int cap: 3000
    readonly property bool settled: lockingIn === 0 || capped
    property int lockingIn: 0
    property bool capped: false
    property var views: []

    function start() {
        capped = false;
        capTimer.restart();
    }

    function add(v) {
        views = views.concat([v]);
        note();
    }

    function remove(v) {
        views = views.filter(x => x !== v);
        note();
    }

    function note() {
        Qt.callLater(recount);
    }

    function recount() {
        lockingIn = views.filter(v => v.lockingIn).length;
    }

    Timer {
        id: capTimer
        interval: root.cap
        onTriggered: root.capped = true
    }
}

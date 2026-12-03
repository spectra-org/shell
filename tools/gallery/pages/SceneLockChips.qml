import QtQuick
import "../shell/core"

// SceneLock with the entries as chips (`[lock] widgets = "chips"`; the docs
// site, 147). Lock reads it from the daemon state, which the gallery puts
// back after every failed connect, so it is set again each time.
SceneLock {
    function chips() {
        const s = Daemon.state;
        if (s && s.lock?.widgets !== "chips")
            Daemon.state = Object.assign({}, s, {
                lock: Object.assign({}, s.lock, {
                    widgets: "chips"
                })
            });
    }

    Component.onCompleted: chips()
    Component.onDestruction: {
        const s = Daemon.state;
        if (s?.lock)
            Daemon.state = Object.assign({}, s, {
                lock: Object.assign({}, s.lock, {
                    widgets: "cards"
                })
            });
    }

    Connections {
        target: Daemon
        function onStateChanged() {
            Qt.callLater(chips);
        }
    }
}

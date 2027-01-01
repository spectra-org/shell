pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// The connection to the router: one Socket, retried until it is there, that
// reads and writes a JSON object per line.
Scope {
    id: root

    property bool running: false
    property var sock: null
    readonly property bool connected: sock !== null && sock.connected

    signal up
    signal down
    signal line(string data)

    function start(): void {
        running = true;
        factory.active = true;
    }

    function send(obj: var): void {
        if (!connected)
            return;
        sock.write(JSON.stringify(obj) + "\n");
        sock.flush();
    }

    function socketPath(): string {
        return Quickshell.env("SPECTRA_SOCKET") || Quickshell.env("XDG_RUNTIME_DIR") + "/spectra.sock";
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
                onRead: data => root.line(data)
            }
            onConnectedChanged: {
                if (connected) {
                    root.sock = this;
                    root.up();
                } else {
                    root.down();
                }
            }
            onError: root.down()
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

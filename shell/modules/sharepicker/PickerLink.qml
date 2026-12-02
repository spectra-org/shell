pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The line back to spectra-share-picker (123): its socket in
// SPECTRA_SHARE_PICKER_SOCKET. `ready` once connected, then one answer (a
// choice as JSON, or `cancel`), then this process quits. Only ids and boxes
// go back, never a title. Without the socket (the gallery, a hand run) it
// only logs the answer's kind.
Singleton {
    id: root

    readonly property string path: Quickshell.env("SPECTRA_SHARE_PICKER_SOCKET") ?? ""
    property bool answered: false

    function send(line: string): void {
        if (sock.connected) {
            sock.write(line + "\n");
            sock.flush();
        }
    }

    function answer(choice: var): void {
        if (answered || !choice)
            return;
        answered = true;
        console.log("share picker: " + choice.kind);
        send(JSON.stringify(choice));
        quit.start();
    }

    function cancel(): void {
        if (answered)
            return;
        answered = true;
        console.log("share picker: cancelled");
        send("cancel");
        quit.start();
    }

    Socket {
        id: sock
        path: root.path
        connected: root.path !== ""
        onConnectedChanged: {
            if (connected)
                root.send("ready");
            else if (!root.answered)
                // The wrapper went (xdph gave up): nothing to answer.
                Qt.quit();
        }
        onError: Qt.quit()
    }

    // Lets the answer leave the socket first.
    Timer {
        id: quit
        interval: 150
        onTriggered: Qt.quit()
    }
}

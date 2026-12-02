pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Tells the daemon the picker is about to copy screens and windows for its
// thumbnails (`own_capture`), so Hyprland's screencast events for those
// copies never count as a share. claim(monitors, addresses, then): `then(ok)`
// runs once the daemon acknowledged (ok true), or at once with ok true when
// no daemon runs (nothing watches for shares then); after 500 ms without an
// acknowledgement ok is false and the picker copies nothing. Window
// addresses only, never titles.
Singleton {
    id: root

    readonly property string path: {
        const explicit = Quickshell.env("SPECTRA_SOCKET");
        return explicit ? explicit : (Quickshell.env("XDG_RUNTIME_DIR") ?? "") + "/spectra.sock";
    }
    // "connecting" | "up" | "none"
    property string daemon: "connecting"
    property var waiting: []

    function claim(monitors: var, windows: var, then: var): void {
        if (daemon === "none") {
            then(true);
            return;
        }
        waiting.push({
            msg: JSON.stringify({
                type: "own_capture",
                monitors: monitors,
                windows: windows
            }),
            then: then
        });
        flush();
    }

    function flush(): void {
        if (daemon !== "up")
            return;
        for (const w of waiting) {
            if (w.sent)
                continue;
            w.sent = true;
            sock.write(w.msg + "\n");
        }
        sock.flush();
        timeout.restart();
    }

    function settle(ok: bool): void {
        const next = waiting.shift();
        if (waiting.length === 0)
            timeout.stop();
        if (next)
            next.then(ok);
    }

    Socket {
        id: sock
        path: root.path
        connected: true
        parser: SplitParser {
            onRead: line => {
                if (line.indexOf("\"own_capture_ok\"") >= 0)
                    root.settle(true);
            }
        }
        onConnectedChanged: {
            if (connected) {
                root.daemon = "up";
                root.flush();
            }
        }
        onError: {
            if (root.daemon !== "connecting")
                return;
            // No daemon: no share detection to fool.
            root.daemon = "none";
            const all = root.waiting;
            root.waiting = [];
            for (const w of all)
                w.then(true);
        }
    }

    Timer {
        id: timeout
        interval: 500
        onTriggered: {
            console.warn("share picker: no reply to own_capture; no thumbnails");
            while (root.waiting.length > 0)
                root.settle(false);
        }
    }

    // A daemon that neither answers nor refuses the connection.
    Timer {
        interval: 1000
        running: root.daemon === "connecting"
        onTriggered: {
            const all = root.waiting;
            root.waiting = [];
            for (const w of all)
                w.then(false);
        }
    }
}

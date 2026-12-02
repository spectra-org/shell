pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtQml.Models

// Client for the spectra daemon (docs/protocol.md). Data only, no visuals.
Singleton {
    id: root

    property var sock: null
    property bool connected: sock !== null && sock.connected
    property bool versionOk: true
    // The daemon's last `state`; until it answers (and while it is gone
    // again) the cached look (StateCache, `cached: true`), so the
    // wallpaper and the bar are there from the first frame.
    property var state: cache.data
    // `state` is the daemon's own (this connection).
    property bool live: false
    // The look of the last live state, shown when the daemon goes away.
    property var lastLook: null
    // Every message but hello, state and error, for the module that owns
    // its type (replies, pushed lists).
    signal message(var msg)
    // The daemon went away: modules drop what it sent them.
    signal reset
    // Each `hello`: on connect and after a config reload, when the
    // daemon's modules start fresh. Report shell-side state again here.
    signal hello

    // A setting as the active modes resolve it (`state.settings`, 127);
    // `fallback` while the daemon does not send it (an older daemon).
    function setting(key: string, fallback: var): var {
        const s = state?.settings;
        return s && (key in s) ? s[key] : fallback;
    }

    // The daemon went away: its live data goes, the look stays.
    function dropLive() {
        versionOk = true;
        if (!live)
            return;
        live = false;
        state = lastLook ?? cache.data;
        root.reset();
    }

    StateCache {
        id: cache
    }

    // With SPECTRA_STARTUP_DEBUG=1, logs `label` with the wall clock in ms,
    // so a script can line it up with the launch.
    readonly property bool probing: Quickshell.env("SPECTRA_STARTUP_DEBUG") === "1"
    property var probed: ({})
    function probe(label) {
        if (!probing || probed[label])
            return;
        probed[label] = true;
        console.log("startup: " + label + " at " + Date.now());
    }
    Component.onCompleted: probe(state?.cached ? "client created, cached state shown" : "client created, no cached state")

    function send(obj) {
        if (!sock || !sock.connected)
            return;
        sock.write(JSON.stringify(obj) + "\n");
        sock.flush();
    }

    function socketPath() {
        const explicit = Quickshell.env("SPECTRA_SOCKET");
        if (explicit)
            return explicit;
        return Quickshell.env("XDG_RUNTIME_DIR") + "/spectra.sock";
    }

    function handle(line) {
        if (!line)
            return;
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            console.warn("spectra: bad json from daemon");
            return;
        }
        if (msg.type === "hello") {
            root.versionOk = msg.version === 1;
            if (!root.versionOk)
                console.warn("spectra: protocol mismatch");
            else
                root.hello();
        } else if (msg.type === "state") {
            if (root.versionOk) {
                root.state = msg;
                root.live = true;
                root.lastLook = cache.pick(msg);
                root.probe("first live state");
                if (Object.keys(msg.wallpaper ?? {}).length > 0)
                    root.probe("first live state with wallpapers");
            }
        } else if (msg.type === "error") {
            console.warn("spectra: daemon error: " + msg.message);
        } else if (root.versionOk || msg.type === "keyring_ready" || msg.type === "own_capture_ok") {
            root.message(msg);
        }
    }

    // A failed connect never resets a Socket (Quickshell only reconnects after
    // a real disconnect), so every retry gets a fresh Socket: toggling
    // `active` destroys the old one and creates a new one that connects on
    // creation.
    Instantiator {
        id: factory
        active: true
        model: 1

        delegate: Socket {
            path: root.socketPath()
            connected: true

            parser: SplitParser {
                onRead: data => root.handle(data)
            }

            onConnectedChanged: {
                if (!connected)
                    root.dropLive();
            }
            onError: root.dropLive()
        }

        onObjectAdded: (index, object) => root.sock = object
        onObjectRemoved: (index, object) => {
            if (root.sock === object)
                root.sock = null;
        }
    }

    // Retries fast at first, then calmer: 100 ms, doubling up to 1 s;
    // back to 100 ms after every connect.
    readonly property int retryFirstMs: 100
    readonly property int retryMaxMs: 1000
    property int retryMs: retryFirstMs
    onConnectedChanged: {
        if (connected) {
            retryMs = retryFirstMs;
            probe("connected");
        }
    }

    Timer {
        interval: root.retryMs
        repeat: true
        running: !root.connected
        onTriggered: {
            root.retryMs = Math.min(root.retryMs * 2, root.retryMaxMs);
            factory.active = false;
            factory.active = true;
        }
    }
}

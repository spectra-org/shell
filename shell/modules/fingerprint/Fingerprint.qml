pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "names.js" as Names

// Fingerprints' data (171 FE1 + FH1, a Settings page since 178). Data
// only. The daemon talks to fprintd (state.fingerprint); this opens
// Settings › Fingerprints, asks for the reader while the page shows
// (`open`, bound by the page) and sends what the page asks. Opened by
// spectra:fingerprints and `spectra fingerprint [enroll <finger>]`
// (through the daemon's `open`).
Singleton {
    id: root

    readonly property var defaultInfo: ({
            enable: false,
            open: 0,
            open_finger: null,
            rev: 0,
            reader: "unknown",
            device: "",
            scan_type: "",
            fingers: [],
            enroll: null,
            error: null,
            working: false
        })
    readonly property var info: Daemon.state?.fingerprint ?? defaultInfo
    readonly property bool enable: info.enable === true
    readonly property var fingers: info.fingers ?? []
    readonly property var enroll: info.enroll ?? null
    readonly property string error: info.error ?? ""
    readonly property string reader: info.reader ?? "unknown"
    readonly property bool swipe: info.scan_type === "swipe"
    readonly property bool working: info.working === true
    // fprintd's names of the enrolled fingers.
    readonly property var added: fingers.map(f => f.finger)

    // Which view the page shows, from the state: "none" (no fprintd or
    // no reader), "busy", "permission", "scan" or "list".
    readonly property string page: {
        if (reader === "no-fprintd" || reader === "none")
            return "none";
        if (error === "busy")
            return "busy";
        if (error === "permission")
            return "permission";
        return enroll !== null ? "scan" : "list";
    }

    // Settings opens or closes at its Fingerprints page (the design
    // connects it: a module never imports another).
    signal pageAsked(bool show)
    // Settings › Fingerprints shows (set by the page).
    property bool open: false
    // A FingerprintPanel shows (the welcome's step, the page's picker).
    property bool panel: false
    // The finger the last enroll asked for (Try again, the busy retry).
    property string lastFinger: ""

    function show(finger: var): void {
        if (!enable)
            return;
        pageAsked(true);
        if (finger)
            add(finger);
    }
    function toggle(): void {
        if (open)
            pageAsked(false);
        else
            show(null);
    }
    // Shown: ask for the reader; left: the daemon drops an enroll or error.
    onOpenChanged: {
        if (open)
            Daemon.send({
                type: "fingerprint",
                op: "refresh"
            });
        else
            send("close");
    }

    function add(finger: string): void {
        if (!Names.FINGERS.includes(finger))
            return;
        lastFinger = finger;
        send("enroll", finger);
    }
    function retry(): void {
        if (lastFinger !== "")
            add(lastFinger);
    }
    // Back to the list (Esc on the scan, Done, Back).
    function stop(): void {
        send("stop");
    }
    // Back to the list from an error page (forgets the error).
    function back(): void {
        send("close");
    }
    function remove(finger: string): void {
        send("delete", finger);
    }
    function removeAll(): void {
        send("delete_all");
    }

    function send(op: string, finger: var): void {
        const m = {
            type: "fingerprint",
            op: op
        };
        if (finger)
            m.finger = finger;
        Daemon.send(m);
    }

    // `spectra fingerprint` bumps `open`: a change
    // within one connection opens the page (the first live state is
    // only the count so far).
    property int seenOpen: -1
    Connections {
        target: Daemon
        function onStateChanged() {
            const n = Daemon.state?.fingerprint?.open;
            if (!Daemon.live || n === undefined)
                return;
            if (root.seenOpen >= 0 && n !== root.seenOpen)
                Qt.callLater(root.show, Daemon.state.fingerprint.open_finger ?? null);
            root.seenOpen = n;
        }
        // `live` is set after the first state of a connection: its count.
        function onLiveChanged() {
            root.seenOpen = Daemon.live ? (Daemon.state?.fingerprint?.open ?? -1) : -1;
        }
        // A daemon that comes (back) while the page shows: ask again.
        function onHello() {
            root.seenOpen = -1;
            if (root.open)
                Daemon.send({
                    type: "fingerprint",
                    op: "refresh"
                });
        }
    }

    // The reader is full or gone: back to the list, which says so.
    onErrorChanged: {
        if (error === "data-full" || error === "disconnected")
            stop();
    }

    // Busy: another program has the reader; tried again every 3 s.
    Timer {
        interval: 3000
        repeat: true
        running: (root.open || root.panel) && root.error === "busy"
        onTriggered: root.retry()
    }

    GlobalShortcut {
        appid: "spectra"
        name: "fingerprints"
        description: "Open or close Settings › Fingerprints (add and remove fingers)"
        onPressed: root.toggle()
    }
}

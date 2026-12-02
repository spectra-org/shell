pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../../core"

// The lock's timing log: `[lock] debug = true` or SPECTRA_LOCK_DEBUG=1.
// Writes $XDG_STATE_HOME/spectra/lock-debug.log: one line per event, ms since
// the last lock request, the monitor in brackets. Only monitor names, image
// kinds and wallpaper paths, never window titles or typed text. Each lock
// starts a new log (the previous one is kept as lock-debug.log.1).
Singleton {
    id: root

    readonly property bool on: Quickshell.env("SPECTRA_LOCK_DEBUG") === "1" || Daemon.state?.lock?.debug === true
    readonly property string dir: Paths.stateDir
    property double t0: Date.now()
    property var lines: []

    // A new lock: a new log.
    function begin(what: string): void {
        if (!on)
            return;
        if (lines.length > 0)
            previous.setText(lines.join("\n") + "\n");
        lines = [];
        t0 = Date.now();
        log("", what + " (" + new Date().toISOString() + ")");
    }

    function log(screen: string, what: string): void {
        if (!on)
            return;
        const line = String(Date.now() - t0).padStart(6, " ") + " ms  [" + (screen || "-") + "] " + what;
        lines.push(line);
        if (lines.length > 4000)
            lines.shift();
        flush.restart();
    }

    Timer {
        id: flush
        interval: 200
        onTriggered: file.setText(root.lines.join("\n") + "\n")
    }

    FileView {
        id: file
        path: root.on ? root.dir + "/lock-debug.log" : ""
        blockLoading: false
        printErrors: false
    }

    FileView {
        id: previous
        path: root.on ? root.dir + "/lock-debug.log.1" : ""
        blockLoading: false
        printErrors: false
    }
}

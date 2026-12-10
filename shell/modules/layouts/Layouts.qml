pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// Dock layouts (166 DK2), data only: the daemon restores a remembered
// workspace layout when a known set of monitors is plugged in again and
// counts it (`state.layouts.restored_seq`); a growing count while the
// daemon is live shows the pill for `pillMs`. Not in game or sharing mode
// (as notification popups), never for the cached or first state.
Singleton {
    id: root

    readonly property var info: Daemon.state?.layouts ?? {
        enable: false,
        saved: [],
        restored: null,
        restored_seq: 0
    }
    readonly property string restored: info.restored ?? ""
    readonly property int seq: info.restored_seq ?? 0
    readonly property int pillMs: 3000
    readonly property bool quiet: {
        const modes = Daemon.state?.modes ?? [];
        return modes.includes("gaming") || modes.includes("sharing");
    }

    // The count when the daemon's state was first seen (a restore before
    // that is old news), -1 until then.
    property int _seen: -1
    property bool showing: false

    onSeqChanged: _check()
    Connections {
        target: Daemon
        function onLiveChanged() {
            root._check();
        }
    }
    function _check(): void {
        if (!Daemon.live)
            return;
        if (_seen < 0 || seq < _seen) {
            _seen = seq;
            return;
        }
        if (seq === _seen)
            return;
        _seen = seq;
        if (quiet || restored === "")
            return;
        showing = true;
        _hide.restart();
    }

    readonly property Timer _hide: Timer {
        interval: root.pillMs
        onTriggered: root.showing = false
    }
}

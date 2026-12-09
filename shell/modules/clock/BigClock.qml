pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../../core"
import "drift.js" as Drift

// The big clock's state (163). Data only, no visuals: where the widget
// shows (`state.clock`) and where it has drifted to.
Singleton {
    id: root

    // Equal to ClockInfo::default(), used without a daemon (off).
    readonly property var defaultInfo: ({
            widget: {
                enable: false,
                monitor: "main",
                monitors: [],
                follow: "busy",
                follow_monitors: [],
                follow_targets: [],
                drift: false
            },
            hidden: false
        })
    readonly property var info: Daemon.state?.clock ?? defaultInfo
    readonly property var widget: info.widget ?? defaultInfo.widget
    // The drift range: this fraction of the screen each way from the centre.
    readonly property real driftRange: widget.drift === false ? 0 : 0.1

    // Home on the monitors the daemon resolved; a mode (locked by default)
    // hides it.
    function widgetOn(name: string): bool {
        return widget.enable === true && !info.hidden && (widget.monitors ?? []).includes(name);
    }

    // The drift offset in px at `minutes` for a screen of w x h.
    function driftAt(minutes: int, w: int, h: int): var {
        return Drift.pixels(minutes, w, h, driftRange);
    }
}

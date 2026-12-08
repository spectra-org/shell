pragma Singleton

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"

// Idle measuring. Data only: reports to the daemon, which decides. While
// the daemon says the screens are dimmed, `screensOffIn` counts down to
// the screens-off stage (from the moment the dim began).
Singleton {
    id: root

    readonly property var info: Daemon.state?.idle ?? {
        enable: false,
        dim_after_s: 0,
        lock_after_s: 0,
        screens_off_after_s: 0,
        suspend_after_s: 0,
        respect_inhibitors: true,
        dimmed: false,
        dim_hint: true
    }

    readonly property bool dimmed: info.dimmed ?? false
    readonly property bool dimHint: info.dim_hint ?? true
    // When the dim began (ms since the epoch) and the clock while dimmed.
    property real dimmedAt: 0
    property real now: 0
    onDimmedChanged: {
        dimmedAt = Date.now();
        now = dimmedAt;
    }
    // Seconds until the screens go off; -1: never, or already due.
    readonly property int screensOffIn: {
        const off = info.screens_off_after_s ?? 0;
        const dim = info.dim_after_s ?? 0;
        if (!dimmed || off <= dim || off === 0)
            return -1;
        const left = Math.ceil(off - dim - (now - dimmedAt) / 1000);
        return left > 0 ? left : -1;
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.dimmed && root.dimHint
        onTriggered: root.now = Date.now()
    }

    function report(stage, idle) {
        Daemon.send({
            type: "idle",
            stage: stage,
            idle: idle
        });
    }

    function reportAll() {
        report("dim", dimMonitor.isIdle);
        report("lock", lockMonitor.isIdle);
        report("screens_off", offMonitor.isIdle);
        report("suspend", suspendMonitor.isIdle);
    }

    IdleMonitor {
        id: dimMonitor
        enabled: root.info.enable && (root.info.dim_after_s ?? 0) > 0
        timeout: root.info.dim_after_s ?? 0
        respectInhibitors: root.info.respect_inhibitors
        onIsIdleChanged: root.report("dim", isIdle)
    }

    IdleMonitor {
        id: lockMonitor
        enabled: root.info.enable && root.info.lock_after_s > 0
        timeout: root.info.lock_after_s
        respectInhibitors: root.info.respect_inhibitors
        onIsIdleChanged: root.report("lock", isIdle)
    }

    IdleMonitor {
        id: offMonitor
        enabled: root.info.enable && root.info.screens_off_after_s > 0
        timeout: root.info.screens_off_after_s
        respectInhibitors: root.info.respect_inhibitors
        onIsIdleChanged: root.report("screens_off", isIdle)
    }

    IdleMonitor {
        id: suspendMonitor
        enabled: root.info.enable && (root.info.suspend_after_s ?? 0) > 0
        timeout: root.info.suspend_after_s ?? 0
        respectInhibitors: root.info.respect_inhibitors
        onIsIdleChanged: root.report("suspend", isIdle)
    }

    Connections {
        target: Daemon

        function onHello() {
            root.reportAll();
        }
    }
}

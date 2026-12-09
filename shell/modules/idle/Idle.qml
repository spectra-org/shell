pragma Singleton

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"

// Idle measuring. Data only: reports to the daemon, which decides.
Singleton {
    id: root

    readonly property var info: Daemon.state?.idle ?? {
        enable: false,
        lock_after_s: 0,
        screens_off_after_s: 0,
        respect_inhibitors: true
    }

    // The screens-off stage is reached (the daemon turns the screens off):
    // the lock rests its fingerprint reader meanwhile.
    readonly property bool screensOff: offMonitor.enabled && offMonitor.isIdle

    function report(stage, idle) {
        Daemon.send({
            type: "idle",
            stage: stage,
            idle: idle
        });
    }

    function reportAll() {
        report("lock", lockMonitor.isIdle);
        report("screens_off", offMonitor.isIdle);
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

    Connections {
        target: Daemon

        function onHello() {
            root.reportAll();
        }
    }
}

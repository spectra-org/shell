pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// Battery mode (166, from the daemon's state.power): on the battery, motion
// calms down (long animations shortened, pulsing dots held still).
Singleton {
    readonly property bool batteryMode: Daemon.state?.power?.battery_mode ?? false
}

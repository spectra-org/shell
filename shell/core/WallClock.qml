pragma Singleton

import Quickshell
import QtQuick

// The one time source for everything that shows the time. It reads the wall
// clock every second: a timer's delay runs on the monotonic clock, which stops
// during sleep, so a timer aimed at the next minute fires that much late.
Singleton {
    id: root

    // Replaced by tools/wallclock-test only.
    property var read: () => new Date()

    // Whole seconds and minutes, changing only when the value does.
    readonly property var second: new Date(secondMs)
    readonly property var minute: new Date(minuteMs)

    property real secondMs: Date.now() - Date.now() % 1000
    readonly property real minuteMs: secondMs - secondMs % 60000

    Timer {
        running: true
        interval: 1000 - Date.now() % 1000
        onTriggered: {
            const ms = root.read().getTime();
            root.secondMs = ms - ms % 1000;
            // Just past the next second; an early tick only schedules again.
            interval = 1000 - ms % 1000 + 10;
            restart();
        }
    }
}

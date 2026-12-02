pragma Singleton

import Quickshell
import QtQuick

// Wall clock for the bar. Ticks every second only if a bar format shows seconds.
Singleton {
    id: root

    readonly property var date: clock.date

    SystemClock {
        id: clock
        precision: BarConfig.needsSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}

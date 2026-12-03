pragma Singleton

import Quickshell
import QtQuick

// Wall clock for the bar. Ticks every second only if a bar format shows seconds.
Singleton {
    id: root

    // A Date that stops the clock (gallery only: its pictures stay the same).
    property var fixed: null
    readonly property var date: fixed ?? clock.date

    SystemClock {
        id: clock
        precision: BarConfig.needsSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}

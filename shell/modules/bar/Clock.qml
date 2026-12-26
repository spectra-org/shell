pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// The bar's time: to the second only if a bar format shows seconds.
Singleton {
    id: root

    // A Date that stops the clock (gallery only: its pictures stay the same).
    property var fixed: null
    readonly property var date: fixed ?? (BarConfig.needsSeconds ? WallClock.second : WallClock.minute)
}

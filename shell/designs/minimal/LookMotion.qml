import QtQuick
import "../../modules/power"

// Calmer motion in battery mode (166): sets Look.reducedMotion, so the long
// shared animations take the short time. A kit without it is left alone.
QtObject {
    readonly property bool reduced: Battery.batteryMode

    function apply(): void {
        if ("reducedMotion" in Look)
            Look.reducedMotion = reduced;
    }
    onReducedChanged: apply()
    Component.onCompleted: apply()
}

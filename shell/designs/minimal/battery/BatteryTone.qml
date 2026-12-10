import QtQuick
import ".."
import "../../../core"
import "../../../modules/power"

// The battery's colours for a power state (166, the mockup's tone()):
//   glyph:  charging primary, on AC the bar icon colour, critical error,
//           low peach, else the bar icon colour
//   icon:   the popout's glyph: as glyph, onSurfaceVariant for the bar
//           icon colour
//   number: the percent: low and critical in their tone, else onSurface
//   fill:   the level bar: charging primary, on AC green, low and critical
//           their tone, else onSurfaceVariant
//   info:   the power state (Power.info or a fake one)
QtObject {
    property var info: null

    readonly property string level: Power.levelOf(info)
    readonly property bool charging: Power.charging(info)
    readonly property bool onAc: !(info?.on_battery ?? false)
    readonly property color warn: level === "critical" ? Theme.error : Theme.peach

    readonly property color glyph: charging ? Theme.primary : level !== "normal" ? warn : Look.barIconColor
    readonly property color icon: charging ? Theme.primary : level !== "normal" ? warn : Theme.onSurfaceVariant
    readonly property color number: level !== "normal" ? warn : Theme.onSurface
    readonly property color fill: charging ? Theme.primary : onAc ? Theme.green : level !== "normal" ? warn : Theme.onSurfaceVariant
}

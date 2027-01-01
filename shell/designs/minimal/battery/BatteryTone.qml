import QtQuick
import ".."
import "../../../core"

// The battery's colours for a power state (166, the mockup's tone()):
//   glyph:  charging primary, on AC the bar icon colour, critical error,
//           low peach, else the bar icon colour
//   icon:   the popout's glyph: as glyph, onSurfaceVariant for the bar
//           icon colour
//   number: the percent: low and critical in their tone, else onSurface
//   fill:   the level bar: charging primary, on AC green, low and critical
//           their tone, else onSurfaceVariant
//   info:   a battery state in power@1's shape (its `level` is used as is)
QtObject {
    property var info: null

    readonly property bool charging: BatteryRules.charging(info)
    readonly property bool onAc: !(info?.onBattery ?? false)
    // power@1's level; a battery it does not rate (a lock row's peripheral
    // or phone) is low and critical by the thresholds, only on its battery.
    readonly property string level: info?.level ?? (onAc ? "normal" : (info?.percent ?? 0) <= (info?.critical ?? 5) ? "critical" : (info?.percent ?? 0) <= (info?.low ?? 15) ? "low" : "normal")
    readonly property color warn: level === "critical" ? Theme.error : Theme.peach

    readonly property color glyph: charging ? Theme.primary : level !== "normal" ? warn : Look.barIconColor
    readonly property color icon: charging ? Theme.primary : level !== "normal" ? warn : Theme.onSurfaceVariant
    readonly property color number: level !== "normal" ? warn : Theme.onSurface
    readonly property color fill: charging ? Theme.primary : onAc ? Theme.green : level !== "normal" ? warn : Theme.onSurfaceVariant
}

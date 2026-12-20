import QtQuick
import "../../../core"
import ".."

// A picker tile's picture: the monitors as small boxes side by side; for
// Mirror they overlap, for Only one the others are outlines.
//   kind, only (a connector), monitors, on (the tile is chosen)
Item {
    id: root

    property string kind: "extend"
    property string only: ""
    property var monitors: []
    property bool on: false
    readonly property int n: Math.max(1, monitors.length)
    readonly property real box: (width - (n - 1) * Look.space.xs) / n

    implicitWidth: Look.control.lg * 2
    implicitHeight: Look.control.lg + Look.space.xs

    Repeater {
        model: root.monitors

        Rectangle {
            required property var modelData
            required property int index
            readonly property bool dim: root.kind === "only" && modelData.now.output !== root.only

            x: root.kind === "mirror" ? index * Look.space.md : index * (root.box + Look.space.xs)
            y: root.kind === "mirror" ? index * Look.space.xs : 0
            width: root.kind === "mirror" ? root.width - (root.n - 1) * Look.space.md : root.box
            height: root.height - (root.kind === "mirror" ? (root.n - 1) * Look.space.xs : 0)
            radius: Look.radiusSmall / 2
            color: dim ? "transparent" : root.on ? Theme.primary : Theme.outlineVariant
            opacity: dim ? 1 : root.kind === "mirror" ? 0.7 : 1
            border.width: Look.stroke.hairline
            border.color: root.on ? Theme.primary : Theme.outline
        }
    }
}

import QtQuick
import QtQuick.Shapes
import ".."
import "../../../core"
import "../blocks"

// One battery as a ring on the lock's Power card (LD1): a 48 px ring
// with the device's glyph inside, the percent and the name under it.
// Charging: the arc in primary and a bolt badge on the ring. Away: a
// dashed, dimmed ring and "away". Tones from BatteryTone.
//   glyph, name
//   level:    0..1
//   charging, away
Item {
    id: root

    property string glyph: "devices"
    property string name: ""
    property real level: 0
    property bool charging: false
    property bool away: false

    readonly property real size: 2 * Look.space.xl

    BatteryTone {
        id: tone
        info: ({
                percent: Math.round(root.level * 100),
                charge: root.charging ? "charging" : "discharging",
                on_battery: true
            })
    }

    implicitHeight: col.implicitHeight
    opacity: away ? 0.55 : 1

    Column {
        id: col
        width: parent.width
        spacing: Look.space.xs

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.size
            height: root.size

            Ring {
                visible: !root.away
                anchors.fill: parent
                size: root.size
                thickness: Look.space.xs
                value: root.level
                accent: tone.icon
                track: Theme.surfaceContainerHighest
            }
            Shape {
                visible: root.away
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.surfaceContainerHighest
                    strokeWidth: Look.space.xs
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [0.75, 1.25]
                    capStyle: ShapePath.FlatCap
                    PathAngleArc {
                        centerX: root.size / 2
                        centerY: root.size / 2
                        radiusX: (root.size - Look.space.xs) / 2
                        radiusY: radiusX
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }
            Icon {
                anchors.centerIn: parent
                name: root.glyph
                size: Look.icon.md
                color: root.away ? Theme.outline : Theme.onSurface
            }
            // The bolt badge, rimmed in the card's colour.
            Rectangle {
                visible: root.charging && !root.away
                x: parent.width - width / 2 - Look.space.xs / 2
                y: 0
                width: Look.space.lg + Look.space.xs / 2
                height: width
                radius: Look.radiusFull
                color: Theme.primary
                border.width: Look.stroke.ring
                border.color: Look.surfaceColor("high")

                Icon {
                    anchors.centerIn: parent
                    name: "bolt"
                    size: Look.icon.sm - Look.space.xs / 2
                    filled: true
                    color: Theme.onPrimary
                }
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "bodyStrong"
            tabular: true
            color: root.away ? Theme.outline : tone.number
            text: root.away ? "away" : Math.round(root.level * 100) + " %"
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "caption"
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: root.name
        }
    }
}

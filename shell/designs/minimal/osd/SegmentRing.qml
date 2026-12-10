pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import ".."
import "../../../core"

// A ring split into `steps` arcs (166 KB: the keyboard backlight's
// levels), the first `lit` in the accent, the rest as the track; from 12
// o'clock clockwise. Children are laid over it, like Ring's.
Item {
    id: root

    property int steps: 3
    property int lit: 0
    property real size: Look.ringSize
    property real thickness: Look.ringThickness
    property color accent: Theme.tertiary
    property color track: Theme.surfaceContainerHighest

    readonly property real _r: (size - thickness) / 2
    // The gap between arcs, in degrees (the round caps eat into it).
    readonly property real _gap: 360 * (thickness * 1.6) / (2 * Math.PI * _r)
    readonly property real _sweep: 360 / Math.max(1, steps) - _gap

    implicitWidth: size
    implicitHeight: size

    Repeater {
        model: root.steps

        Shape {
            id: seg
            required property int index
            anchors.centerIn: parent
            width: root.size
            height: root.size
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: seg.index < root.lit ? root.accent : root.track
                strokeWidth: root.thickness
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: root.size / 2
                    centerY: root.size / 2
                    radiusX: root._r
                    radiusY: root._r
                    startAngle: -90 + root._gap / 2 + seg.index * (root._sweep + root._gap)
                    sweepAngle: root._sweep
                }
            }
        }
    }
}

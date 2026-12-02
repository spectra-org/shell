pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../../core"
import "../../../modules/sharepicker/picker.js" as P
import "../blocks"
import ".."

// SP1's Screens: the outputs where they really are, scaled into the box,
// each a still thumbnail with its name and size under it (123).
//   outputs ([{name, x, y, w, h}]), current (index), captures, shot,
//   main (the main monitor's name, marked "main")
//   picked(index)
Rectangle {
    id: root

    property var outputs: []
    property int current: -1
    property bool captures: false
    property int shot: 0
    property string main: ""

    signal picked(int index)

    readonly property int labelRoom: Look.control.sm
    readonly property var boxes: P.mapLayout(outputs, width - 2 * Look.space.xl, height - 2 * Look.space.xl - labelRoom, Look.space.sm)

    radius: Look.radiusNormal
    color: Theme.surface

    Repeater {
        model: root.boxes.length

        // A card like the Windows cards: tinted and its thumbnail ringed when
        // chosen; the name and size elide inside it (nothing moves).
        Rectangle {
            id: mon
            required property int index
            readonly property var box: root.boxes[index]
            readonly property var output: root.outputs[index]
            readonly property bool chosen: index === root.current

            x: Look.space.xl + box.x - Look.space.sm
            y: Look.space.xl + box.y - Look.space.sm
            width: box.w + 2 * Look.space.sm
            height: box.h + root.labelRoom + Look.space.sm
            radius: Look.radiusNormal
            color: chosen ? Theme.primaryContainer : "transparent"

            Thumb {
                id: thumb
                x: Look.space.sm
                y: Look.space.sm
                width: mon.box.w
                height: mon.box.h
                radius: Look.radiusSmall
                source: Quickshell.screens.find(s => s.name === mon.output.name) ?? null
                captures: root.captures
                shot: root.shot
                glyph: "monitor"
            }

            SelectionRing {
                anchors.fill: thumb
                anchors.margins: -Look.stroke.ring
                radius: Look.radiusSmall + Look.stroke.ring
                shown: mon.chosen
            }

            Row {
                x: Look.space.sm
                width: mon.box.w
                clip: true
                y: Look.space.sm + mon.box.h + Look.space.sm
                spacing: Look.space.sm - Look.space.xs / 2
                Label {
                    role: "label"
                    color: mon.chosen ? Theme.onPrimaryContainer : Theme.onSurface
                    text: mon.output.name
                }
                Label {
                    role: "bodySmall"
                    color: Theme.onSurfaceVariant
                    text: mon.output.w + "×" + mon.output.h + (mon.output.name === root.main ? " · here" : "")
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(mon.index)
            }
        }
    }
}

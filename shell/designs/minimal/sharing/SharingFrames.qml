pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The share frames themselves: [{x, y, w, h, dashed,
// radius, power}] in this item's coordinates. A whole area (radius unset)
// gets the bar fillets' radius, dashed for a region (unknown box); a window
// its own corners (SharingFramePath). SharingFrame is the window around them.
Item {
    id: root

    property var frames: []
    // Window frames only: faded out while a window moves.
    property real windowOpacity: 1

    Repeater {
        model: root.frames

        Item {
            id: f
            required property var modelData
            readonly property bool whole: modelData.radius === undefined || modelData.radius === null

            x: modelData.x
            y: modelData.y
            width: modelData.w
            height: modelData.h
            opacity: f.whole ? 1 : root.windowOpacity

            SharingFrameLine {
                visible: f.whole && !f.modelData.dashed
                anchors.fill: parent
                radius: Look.barFillet
            }
            SharingFramePath {
                visible: !f.whole
                anchors.fill: parent
                radius: f.modelData.radius ?? 0
                power: f.modelData.power ?? 2
                line: f.modelData.line ?? Look.sharingFrame
            }
            DashedFrame {
                visible: f.modelData.dashed
                anchors.fill: parent
                color: Theme.error
                line: Look.sharingFrame
                radius: Look.barFillet
            }
        }
    }
}

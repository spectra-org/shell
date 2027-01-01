pragma ComponentBehavior: Bound

import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// BarIndicator's outputs look: a pill with a glyph per choice, the active
// one filled (urgent: in error); with one choice or none, just the glyph.
//   indicator: the BarIndicator it draws
Pill {
    id: root

    required property var indicator
    readonly property var item: indicator.it

    padding: Look.space.xs
    spacing: Look.space.xs

    Icon {
        visible: root.indicator.single
        name: root.item.icon
        size: Look.barIconSize
        filled: root.indicator.fill
        color: root.indicator.tint
    }

    Repeater {
        model: root.indicator.single ? [] : root.indicator.choices

        Rectangle {
            id: slot
            required property var modelData
            readonly property bool isActive: modelData.active

            width: Look.barAudioSlot
            height: Look.barAudioSlot
            radius: Look.radiusFull
            color: !isActive ? "transparent" : root.indicator.urgent ? Theme.error : Theme.primary

            Accessible.role: Accessible.Button
            Accessible.name: slot.modelData.label + (slot.isActive ? " (active)" : "")
            Accessible.onPressAction: root.indicator.act("pick", 0, slot.modelData.id)

            Icon {
                anchors.centerIn: parent
                name: slot.modelData.icon
                size: Look.barIconSize
                filled: (Look.barIconFilled || slot.isActive) && !slot.modelData.outline
                color: !slot.isActive ? Look.barIconColor : root.indicator.urgent ? Theme.onError : Theme.onPrimary
            }

            // Only while a click runs the item's primary; else the
            // indicator's own action runs.
            MouseArea {
                anchors.fill: parent
                enabled: root.indicator.actionOf(Qt.LeftButton) === root.item.actions?.primary
                cursorShape: Qt.PointingHandCursor
                onClicked: root.indicator.act("pick", 0, slot.modelData.id)
                onWheel: wheel => root.indicator.wheelStep(wheel)
            }
        }
    }
}

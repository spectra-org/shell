pragma ComponentBehavior: Bound

import QtQuick
import Spectra.Design

// Shared workspaces while sharing, in two layers. Under the active pill
// (`over` false): "tint" fills a shared slot red. Over it (`over` true):
// "encase" outlines the whole slot (its symbols included), "dot" rings its
// dot, "tint" outlines the active slot.
Item {
    id: layer

    // The WorkspacesBar it draws for.
    required property Item bar
    property bool over: false

    width: Look.barWsSlot
    height: layer.bar.areaHeight

    Repeater {
        model: !layer.over && layer.bar.mark === "tint" ? layer.bar.slots : []

        Rectangle {
            required property var modelData
            required property int index
            visible: layer.bar.isShared(modelData)
            y: layer.bar.layout[index]?.top ?? 0
            width: Look.barWsSlot
            height: layer.bar.layout[index]?.height ?? Look.barWsSlot
            radius: Look.radiusFull
            color: Qt.alpha(Theme.error, Look.sharingTint)
        }
    }

    Repeater {
        model: layer.over && layer.bar.mark !== "none" ? layer.bar.slots : []

        Item {
            required property var modelData
            required property int index
            visible: layer.bar.isShared(modelData) && (layer.bar.mark !== "tint" || modelData.active)
            y: layer.bar.layout[index]?.top ?? 0
            width: Look.barWsSlot
            height: layer.bar.layout[index]?.height ?? Look.barWsSlot

            Rectangle {
                visible: layer.bar.mark !== "dot"
                anchors.fill: parent
                radius: Look.radiusFull
                color: "transparent"
                border.width: Look.stroke.ring
                border.color: Theme.error
            }
            Rectangle {
                visible: layer.bar.mark === "dot"
                readonly property real size: Look.barWsSlot - 2 * Look.stroke.hairline
                x: (Look.barWsSlot - size) / 2
                y: (Look.barWsSlot - size) / 2
                width: size
                height: size
                radius: Look.radiusFull
                color: "transparent"
                border.width: Look.stroke.ring
                border.color: Theme.error
            }
        }
    }
}

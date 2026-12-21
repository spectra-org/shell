pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "blocks"

// The slots, drawn twice: on the pill's background, and in onPrimary
// inside the active pill (inverted), so a slot half under the pill
// mid-slide changes colour where the pill covers it.
Item {
    id: slotLayer

    // The BarWorkspaces it draws for.
    required property Item bar

    property bool inverted: false

    width: Look.barWsSlot
    height: slotLayer.bar.areaHeight

    Repeater {
        model: slotLayer.bar.slots

        Item {
            id: cell
            required property var modelData
            required property int index

            readonly property bool used: modelData.occupied
            readonly property var symbols: slotLayer.bar.merged ? [] : (modelData.symbols ?? [])
            readonly property color ink: slotLayer.inverted ? (slotLayer.bar.quiet ? Theme.onSurface : Theme.onPrimary) : (slotLayer.bar.mark === "tint" && slotLayer.bar.isShared(cell.modelData)) ? Theme.error : (cell.used || cell.modelData.active) ? Theme.onSurface : Theme.outline

            y: slotLayer.bar.layout[index]?.top ?? 0
            width: Look.barWsSlot
            height: slotLayer.bar.layout[index]?.height ?? Look.barWsSlot

            Item {
                width: Look.barWsSlot
                height: Look.barWsSlot

                Label {
                    visible: slotLayer.bar.numbers
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    role: Look.barWsRole
                    tabular: true
                    elide: Text.ElideRight
                    color: cell.ink
                    text: cell.modelData.label
                }

                Rectangle {
                    visible: !slotLayer.bar.numbers
                    anchors.centerIn: parent
                    width: cell.used || cell.modelData.active ? Look.barWsDot : Look.barWsDotEmpty
                    height: width
                    radius: Look.radiusFull
                    color: cell.ink
                }
            }

            // Past max_windows: "+N" as one more row.
            Label {
                visible: !slotLayer.bar.merged && (cell.modelData.more ?? 0) > 0
                y: Look.barWsSlot + cell.symbols.length * Look.barWsRow
                width: Look.barWsSlot
                height: Look.barWsSymbol
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                role: Look.barWsNameRole
                tabular: true
                color: cell.ink
                text: "+" + (cell.modelData.more ?? 0)
            }

            Repeater {
                model: cell.symbols

                Icon {
                    required property string modelData
                    required property int index
                    x: (Look.barWsSlot - size) / 2
                    y: Look.barWsSlot + index * Look.barWsRow
                    name: modelData
                    size: Look.barWsSymbol
                    // [bar.workspaces] focused, only with only = "active":
                    // only the focused window filled.
                    filled: slotLayer.inverted && !slotLayer.bar.quiet && (!slotLayer.bar.onlyActive || slotLayer.bar.cfg.focused === false || index === cell.modelData.focused)
                    color: cell.ink
                }
            }

            // Only the base layer takes clicks; reaches into the gaps.
            MouseArea {
                enabled: !slotLayer.inverted
                anchors.fill: parent
                anchors.topMargin: -Look.barWsGap / 2
                anchors.bottomMargin: -Look.barWsGap / 2
                cursorShape: Qt.PointingHandCursor
                onClicked: slotLayer.bar.workspaces.activate(cell.modelData)
            }

            Accessible.role: slotLayer.inverted ? Accessible.NoRole : Accessible.Button
            Accessible.name: "Workspace " + modelData.label
            Accessible.onPressAction: if (!slotLayer.inverted)
                slotLayer.bar.workspaces.activate(cell.modelData)
        }
    }
}

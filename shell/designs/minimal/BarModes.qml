pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "blocks"
import "sharing"

// One symbol per active mode. Hidden when there are none. Sharing: with the share
// look "chip" on this bar, the chip instead of the plain glyph; with "tab" or
// "bar" the glyph in error red.
//   shareLook: the share indicator's look on this bar ("" none)
//   popouts:   the bar's BarPopoutState (the chip's card)
//   modes:     the active modes (default: live)
Item {
    id: root

    property string shareLook: ""
    property var popouts: null
    property var modes: Daemon.state?.modes ?? []
    readonly property var symbols: ({
            gaming: "sports_esports",
            sharing: "screen_share"
        })
    readonly property bool empty: modes.length === 0

    implicitHeight: column.implicitHeight

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Look.space.sm

        Repeater {
            model: root.modes

            Loader {
                id: slot
                required property string modelData
                readonly property bool chip: modelData === "sharing" && root.shareLook === "chip"

                anchors.horizontalCenter: parent?.horizontalCenter
                sourceComponent: chip ? chipComp : glyphComp

                Component {
                    id: chipComp
                    SharingChip {
                        popouts: root.popouts
                    }
                }
                Component {
                    id: glyphComp
                    Icon {
                        name: root.symbols[slot.modelData] ?? "radio_button_checked"
                        size: Look.barIconSize
                        color: slot.modelData === "sharing" && root.shareLook !== "" ? Theme.error : Look.barIconColor
                        Accessible.name: slot.modelData + " mode"
                    }
                }
            }
        }
    }
}

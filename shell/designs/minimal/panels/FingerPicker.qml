pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/fingerprint"
import "../../../modules/fingerprint/names.js" as Names
import ".."
import "../blocks"

// FH1's ten fingers as two hands side by side (the welcome's fingerprint
// page): pick one; an added one is disabled. The model is the menu's
// (names.js FINGERS, free).
//   current: the picked finger's index in Names.FINGERS (-1 none)
//   picked(index)
Row {
    id: root

    property int current: -1
    signal picked(int index)

    spacing: Look.space.xl

    Repeater {
        model: ["Left hand", "Right hand"]

        Column {
            id: hand
            required property string modelData
            required property int index
            width: (root.width - root.spacing) / 2
            spacing: Look.space.xs

            Label {
                x: Look.space.md
                role: "caption"
                font.weight: Font.Medium
                color: Theme.outline
                text: hand.modelData.toUpperCase()
            }
            Repeater {
                model: 5

                ListRow {
                    id: finger
                    required property int index
                    readonly property int at: hand.index * 5 + index
                    readonly property bool isFree: Names.free(Fingerprint.added, at)
                    readonly property bool on: root.current === at
                    width: hand.width
                    implicitHeight: Look.control.md
                    radius: Look.radiusSmall
                    enabled: isFree
                    selected: on
                    Accessible.name: Names.short(Names.FINGERS[at])
                    onClicked: root.picked(at)

                    Icon {
                        id: radio
                        x: Look.space.md
                        anchors.verticalCenter: parent.verticalCenter
                        name: finger.on ? "radio_button_checked" : "radio_button_unchecked"
                        size: Look.icon.md
                        color: finger.on ? Theme.primary : Theme.outline
                    }
                    Label {
                        anchors.left: radio.right
                        anchors.leftMargin: Look.space.md
                        anchors.verticalCenter: parent.verticalCenter
                        color: finger.isFree ? finger.fg : Theme.outline
                        text: Names.short(Names.FINGERS[finger.at]).replace(/^(Left|Right) (.)/, (m, h, c) => c.toUpperCase())
                    }
                    Label {
                        anchors.right: parent.right
                        anchors.rightMargin: Look.space.md
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !finger.isFree
                        role: "caption"
                        color: Theme.outline
                        text: "added"
                    }
                }
            }
        }
    }
}

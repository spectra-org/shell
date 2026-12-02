pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "blocks"

Column {
    id: list

    // The BarWorkspaces it draws for.
    required property Item bar

    property color tone: Theme.onSurfaceVariant

    spacing: Look.barWsGap

    // One special workspace: its glyph (icon or letter); open, on a
    // tertiary highlight, and with `name` / `windows` its upright name and
    // its windows' symbols under the glyph. A click toggles it on this
    // monitor.
    component SpecialCell: Item {
        id: sc

        required property var modelData
        property color tone: Theme.onSurfaceVariant

        readonly property bool open: modelData.open
        readonly property bool showName: open && list.bar.specialCfg.name === true
        readonly property var wins: open && list.bar.specialCfg.windows === true ? modelData.symbols : []
        readonly property real nameHeight: showName ? nameText.implicitWidth + Look.space.xs : 0
        property color ink: open ? Theme.onTertiary : tone

        width: Look.barWsSlot
        height: Look.barWsSlot + nameHeight + wins.length * Look.barWsRow
        clip: true

        Behavior on height {
            SmallAnim {}
        }
        Behavior on ink {
            SmallColorAnim {}
        }

        // This special workspace is shared (on this monitor).
        Rectangle {
            visible: list.bar.mark !== "none" && list.bar.marks.specials.indexOf(sc.modelData.name) >= 0
            z: 1
            anchors.fill: parent
            radius: Look.radiusFull
            color: list.bar.mark === "tint" ? Qt.alpha(Theme.error, Look.sharingTint) : "transparent"
            border.width: list.bar.mark === "tint" ? 0 : Look.stroke.ring
            border.color: Theme.error
        }

        Rectangle {
            anchors.fill: parent
            radius: Look.radiusFull
            color: Theme.tertiary
            opacity: sc.open ? 1 : 0

            Behavior on opacity {
                SmallAnim {}
            }
        }

        Icon {
            visible: sc.modelData.glyph.icon !== ""
            x: (Look.barWsSlot - size) / 2
            y: (Look.barWsSlot - size) / 2
            name: sc.modelData.glyph.icon
            size: Look.barWsSymbol
            filled: sc.open
            color: sc.ink
        }

        Label {
            visible: sc.modelData.glyph.letter !== ""
            width: Look.barWsSlot
            height: Look.barWsSlot
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            role: Look.barWsRole
            color: sc.ink
            text: sc.modelData.glyph.letter
        }

        // Written upwards: rotated a quarter turn back about its centre.
        Item {
            visible: sc.showName
            y: Look.barWsSlot
            width: Look.barWsSlot
            height: nameText.implicitWidth

            Label {
                id: nameText
                anchors.centerIn: parent
                rotation: -90
                role: Look.barWsNameRole
                color: Theme.onTertiary
                text: sc.modelData.name.toUpperCase()
            }
        }

        Repeater {
            model: sc.wins

            Icon {
                required property string modelData
                required property int index
                x: (Look.barWsSlot - size) / 2
                y: Look.barWsSlot + sc.nameHeight + index * Look.barWsRow
                name: modelData
                size: Look.barWsSymbol
                filled: true
                color: Theme.onTertiary
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: -Look.barWsGap / 2
            anchors.bottomMargin: -Look.barWsGap / 2
            cursorShape: Qt.PointingHandCursor
            onClicked: list.bar.workspaces.toggleSpecial(sc.modelData.name)
        }

        Accessible.role: Accessible.Button
        Accessible.name: "Special workspace " + modelData.name
        Accessible.onPressAction: list.bar.workspaces.toggleSpecial(sc.modelData.name)
    }

    Repeater {
        model: list.bar.specials

        SpecialCell {
            tone: list.tone
        }
    }
}

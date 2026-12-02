pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/media"
import "blocks"
import "motion"

// The "dots" switcher: ‹ a dot per player › under the card, the shown
// one long, one that plays while another is shown ringed. The arrows (and
// the wheel over the card, MediaCard) step through the players and pin the
// one shown; a click on a dot pins that one. Set `width`.
//   players: all players
//   player:  the shown one
Item {
    id: root

    property var players: []
    property var player: null

    implicitHeight: Look.control.sm

    IconButton {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        size: "sm"
        kind: "plain"
        icon: "chevron_left"
        accessibleName: "Previous player"
        enabled: root.players.length > 1
        onClicked: Media.step(-1, root.players, root.player)
    }

    Row {
        anchors.centerIn: parent
        spacing: Look.space.sm

        Repeater {
            model: root.players

            Item {
                id: dot

                required property var modelData
                readonly property bool on: modelData === root.player
                readonly property bool ringed: !on && (modelData?.isPlaying ?? false)

                width: (on ? Look.mediaDotOn : Look.mediaDot) + 2 * Look.stroke.ringGap
                height: Look.mediaDot + 2 * Look.stroke.ringGap
                Accessible.role: Accessible.Button
                Accessible.name: Media.labelOf(modelData, root.players)
                Behavior on width {
                    SmallAnim {}
                }

                Rectangle {
                    anchors.fill: parent
                    visible: dot.ringed
                    radius: Look.radiusFull
                    color: "transparent"
                    border.width: Look.stroke.hairline
                    border.color: Theme.primary
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - 2 * Look.stroke.ringGap
                    height: Look.mediaDot
                    radius: Look.radiusFull
                    color: dot.on || dot.ringed ? Theme.primary : Theme.outline
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -Look.space.xs
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Media.pin(dot.modelData)
                }
            }
        }
    }

    IconButton {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        size: "sm"
        kind: "plain"
        icon: "chevron_right"
        accessibleName: "Next player"
        enabled: root.players.length > 1
        onClicked: Media.step(1, root.players, root.player)
    }
}

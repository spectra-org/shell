pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/media"
import "blocks"

// The other players ("below" switcher): under a hairline, every player but the shown one
// as a mini row with its own play/pause; a click shows and pins it. With
// `rows` > 0 (the widget's steady height) that many rows are kept, and
// when more players exist the last one becomes "+N more" (a click shows and
// pins the next hidden one, so clicks step through them). Set `width`.
//   players: all players
//   player:  the shown one
//   rows:    rows kept (0: as many as there are)
Column {
    id: root

    property var players: []
    property var player: null
    property int rows: 0

    readonly property var others: {
        const out = [];
        for (let i = 0; i < players.length; i++) {
            if (players[i] !== player)
                out.push(players[i]);
        }
        return out;
    }
    readonly property bool capped: rows > 0 && others.length > rows
    readonly property var shown: capped ? others.slice(0, rows - 1) : others
    readonly property int more: others.length - shown.length
    readonly property int slots: rows > 0 ? rows : shown.length

    spacing: Look.space.xs

    Rectangle {
        width: parent.width
        height: Look.stroke.hairline
        color: Theme.outlineVariant
    }

    // The rows' area keeps its height (rows > 0) so nothing moves.
    Item {
        width: parent.width
        height: root.slots * Look.mediaMiniRow + Math.max(0, root.slots - 1) * Look.space.xs

        Column {
            width: parent.width
            spacing: Look.space.xs

            Repeater {
                model: root.shown

                MediaMiniRow {
                    required property var modelData
                    width: parent.width
                    player: modelData
                    players: root.players
                    onClicked: Media.pin(modelData)
                }
            }

            ListRow {
                visible: root.capped
                width: parent.width
                height: Look.mediaMiniRow
                radius: Look.radiusSmall
                Accessible.name: moreLabel.text
                onClicked: Media.pin(root.others[root.shown.length])

                Label {
                    id: moreLabel
                    x: Look.space.sm
                    anchors.verticalCenter: parent.verticalCenter
                    role: "label"
                    color: Theme.onSurfaceVariant
                    text: "+" + root.more + " more"
                }
            }
        }
    }
}

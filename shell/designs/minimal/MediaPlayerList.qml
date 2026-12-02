pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/media"
import "blocks"

// The "pill" switcher's list: every player as a row (MediaMiniRow, the shown one
// tinted) on a raised surface over the card; picking one shows and pins it
// and closes the list. Esc closes it (the window holds the keyboard and a
// focus grab while it is open: a click elsewhere closes it too). Scrolls
// when it is taller than `maxHeight`. Set `width`.
//   players: all players
//   player:  the shown one
//   maxHeight: the room it has
Surface {
    id: root

    property var players: []
    property var player: null
    property real maxHeight: 0

    level: "high"
    floating: true
    radius: Look.radiusSmall
    height: Math.min(maxHeight, list.contentHeight + 2 * Look.space.xs)

    Keys.onEscapePressed: Media.closeList()
    onVisibleChanged: {
        if (visible)
            forceActiveFocus();
    }

    // Clicks between the rows stay in the list.
    MouseArea {
        anchors.fill: parent
    }

    StyledListView {
        id: list
        anchors.fill: parent
        anchors.margins: Look.space.xs
        clip: true
        spacing: Look.stroke.ring
        boundsBehavior: Flickable.StopAtBounds
        model: root.players

        delegate: MediaMiniRow {
            required property var modelData
            width: ListView.view.width
            height: Look.mediaListRow
            player: modelData
            players: root.players
            selected: modelData === root.player
            onClicked: {
                Media.pin(modelData);
                Media.closeList();
            }
        }
    }
}

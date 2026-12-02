import QtQuick
import "../../../core"
import "../../../modules/media"
import ".."
import "../blocks"

// The up-next place for another player (one skeleton for every player): where
// it plays ("Mozilla zen · youtube.com") with its glyph; a click takes you to the
// player's window (Media.focusPlayer). The same height as the own player's up
// next. Fill the place.
//   player:  the MprisPlayer
//   source:  its name and site
//   line:    one line (the "header" switcher's up-next line) instead of caption + body
ListRow {
    id: root

    property var player: null
    property string source: ""
    property bool line: false

    // Its window can always be looked for (Raise, then the daemon focuses the
    // window of the player's pid).
    readonly property bool raisable: player !== null

    radius: line ? Look.radiusSmall : Look.radiusInside(Look.radiusLarge)
    enabled: raisable
    Accessible.name: raisable ? "Open " + source : source
    onClicked: Media.focusPlayer(player)

    Rectangle {
        anchors.fill: parent
        visible: !root.line
        radius: parent.radius
        color: Look.surfaceColor("high")
        z: -1
    }
    Row {
        x: root.line ? Look.space.sm : Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 2 * x - Look.icon.md - Look.space.sm
        spacing: Look.space.sm

        MediaGlyph {
            anchors.verticalCenter: parent.verticalCenter
            player: root.player
            size: root.line ? Look.icon.sm : Look.icon.md
            color: Theme.onSurfaceVariant
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (root.line ? Look.icon.sm : Look.icon.md) - parent.spacing

            Label {
                visible: !root.line
                role: "caption"
                color: Theme.onSurfaceVariant
                text: "Playing in"
            }
            Label {
                width: parent.width
                role: "body"
                elide: Text.ElideRight
                text: root.source
            }
        }
    }
    Icon {
        anchors.right: parent.right
        anchors.rightMargin: root.line ? Look.space.sm : Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        visible: root.raisable
        name: "open_in_new"
        size: Look.icon.md
        color: Theme.onSurfaceVariant
    }
}

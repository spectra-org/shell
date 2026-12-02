import QtQuick
import "../../core"
import "../../modules/media"
import "blocks"

// The "pill" switcher: the player line under the artist as a pill, the app
// glyph, its label, "· N" when there are several players and ▾ (▴ while
// the list is open). A click emits clicked() (open or close the list).
//   player:  the shown one
//   players: all players
//   open:    the list is open
//   maxWidth: the room it has
ButtonBase {
    id: root

    property var player: null
    property var players: []
    property bool open: false
    property real maxWidth: 0

    readonly property string label: Media.labelOf(player, players)
    readonly property real chrome: Look.space.sm + Look.space.xs + 2 * Look.icon.sm + 2 * Look.space.xs + (count.visible ? count.implicitWidth + Look.space.xs : 0)

    width: Math.min(maxWidth, chrome + name.implicitWidth)
    height: Look.control.sm - Look.space.sm
    fill: Look.surfaceColor("high")
    contentColor: Theme.onSurface
    Accessible.name: "Players: " + label

    Row {
        x: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.xs

        MediaGlyph {
            anchors.verticalCenter: parent.verticalCenter
            player: root.player
            size: Look.icon.sm
            color: Theme.onSurfaceVariant
        }
        Label {
            id: name
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(implicitWidth, root.width - root.chrome))
            role: "label"
            elide: Text.ElideRight
            text: root.label
        }
        Label {
            id: count
            anchors.verticalCenter: parent.verticalCenter
            visible: root.players.length > 1
            role: "caption"
            color: Theme.onSurfaceVariant
            text: "· " + root.players.length
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.open ? "expand_less" : "expand_more"
            size: Look.icon.sm
            color: Theme.onSurfaceVariant
        }
    }
}

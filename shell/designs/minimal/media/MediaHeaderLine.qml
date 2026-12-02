import QtQuick
import "../../../core"
import "../../../modules/media"
import ".."
import "../blocks"

// The "header" switcher: the shown player as the section's header, in the small
// capitals of the music sidebar and its library header: the app
// glyph, the name (a browser's site after it) and a chevron; on the right
// "+N players" with a playing mark when one of the others plays. A click
// opens the list of every player (the same list as the pill, `opened()`), the
// wheel over it steps through them. Set `width`.
//   players, player, open (the list is open)
//   toggled(): open or close the list
Item {
    id: root

    property var players: []
    property var player: null
    property bool open: false

    signal toggled

    readonly property int others: Math.max(0, players.length - (player ? 1 : 0))
    readonly property bool othersPlay: players.some(p => p !== player && p?.isPlaying)
    readonly property string site: Media.siteOf(player)

    implicitHeight: Look.mediaHeader

    ButtonBase {
        id: button
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(root.width, content.implicitWidth + 2 * Look.space.sm)
        height: Look.mediaHeader
        x: -Look.space.sm
        fill: "transparent"
        contentColor: Theme.onSurface
        Accessible.name: "Players: " + Media.nameOf(root.player)
        onClicked: root.toggled()

        Row {
            id: content
            anchors.centerIn: parent
            spacing: Look.space.xs

            MediaGlyph {
                anchors.verticalCenter: parent.verticalCenter
                player: root.player
                size: Look.icon.sm
                color: Theme.onSurfaceVariant
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 1
                text: root.player ? Media.nameOf(root.player) : "Media"
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.site !== ""
                role: "caption"
                color: Theme.onSurfaceVariant
                text: "· " + root.site
            }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.players.length > 1
                name: root.open ? "expand_less" : "expand_more"
                size: Look.icon.md
                color: Theme.onSurfaceVariant
            }
        }
    }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.others > 0
        spacing: Look.space.xs

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.othersPlay
            name: "graphic_eq"
            size: Look.icon.sm
            color: Theme.primary
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            color: Theme.onSurfaceVariant
            text: "+" + root.others + (root.others === 1 ? " player" : " players")
        }
    }

    WheelHandler {
        enabled: root.players.length > 1
        property real acc: 0
        onWheel: e => {
            acc += e.angleDelta.y;
            while (Math.abs(acc) >= 120) {
                const dir = acc > 0 ? -1 : 1;
                acc -= -dir * 120;
                Media.step(dir, root.players, root.player);
            }
        }
    }
}

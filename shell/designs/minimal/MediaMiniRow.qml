import QtQuick
import Quickshell.Widgets
import "../../core"
import "../../modules/media"
import "../../modules/music"
import "blocks"

// A player as one small row (the "below" switcher and the "pill" list): a small cover,
// title, the app with a playing or paused glyph, and its own play/pause.
// A click on the row emits clicked() (show and pin it). Titles of
// Spectra's own player follow the music module's hiding while sharing.
//   player:   MprisPlayer
//   players:  all players (for the label)
//   selected: the shown one (tinted)
Item {
    id: root

    property var player: null
    property var players: []
    property bool selected: false

    signal clicked

    readonly property bool hideTitle: Media.isOwn(player) && Music.hidden

    implicitHeight: Look.mediaMiniRow

    ListRow {
        id: row
        anchors.fill: parent
        radius: Look.radiusSmall
        selected: root.selected
        Accessible.name: title.text
        onClicked: root.clicked()
    }

    Rectangle {
        id: cover
        x: Look.space.xs
        anchors.verticalCenter: parent.verticalCenter
        width: Look.mediaMiniCover
        height: Look.mediaMiniCover
        radius: Look.radiusInside(Look.radiusSmall)
        color: Theme.surfaceContainerHighest

        MediaGlyph {
            anchors.centerIn: parent
            visible: !art.visible
            player: root.player
            size: Look.icon.sm
            filled: true
            color: Theme.onSurfaceVariant
        }
        ClippingRectangle {
            id: art
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            visible: !root.hideTitle && img.status === Image.Ready

            Image {
                id: img
                anchors.fill: parent
                asynchronous: true
                cache: true
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(2 * Look.mediaMiniCover, 2 * Look.mediaMiniCover)
                source: root.hideTitle ? "" : (root.player?.trackArtUrl ?? "")
            }
        }
    }

    Column {
        anchors.left: cover.right
        anchors.leftMargin: Look.space.sm
        anchors.right: toggle.left
        anchors.rightMargin: Look.space.xs
        anchors.verticalCenter: parent.verticalCenter

        Label {
            id: title
            width: parent.width
            role: "label"
            color: row.fg
            elide: Text.ElideRight
            text: root.hideTitle ? "Hidden" : (root.player?.trackTitle || "Unknown title")
        }
        Row {
            width: parent.width
            spacing: Look.space.xs

            Icon {
                id: stateGlyph
                anchors.verticalCenter: parent.verticalCenter
                name: root.player?.isPlaying ? "graphic_eq" : "pause"
                size: Look.icon.sm
                filled: true
                color: root.player?.isPlaying ? Theme.primary : Theme.outline
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - stateGlyph.width - parent.spacing
                role: "caption"
                color: row.fgVariant
                elide: Text.ElideRight
                text: Media.labelOf(root.player, root.players) + " · " + (root.player?.isPlaying ? "playing" : "paused")
            }
        }
    }

    IconButton {
        id: toggle
        anchors.right: parent.right
        anchors.rightMargin: Look.space.xs
        anchors.verticalCenter: parent.verticalCenter
        size: "sm"
        kind: "plain"
        icon: root.player?.isPlaying ? "pause" : "play_arrow"
        iconFilled: true
        contentColor: root.player?.isPlaying ? Theme.primary : Theme.onSurfaceVariant
        accessibleName: root.player?.isPlaying ? "Pause" : "Play"
        enabled: root.player?.canTogglePlaying ?? false
        onClicked: Media.toggleOf(root.player)
    }
}

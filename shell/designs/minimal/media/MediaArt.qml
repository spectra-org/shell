import QtQuick
import Quickshell.Widgets
import "../../../core"
import "../../../modules/music"
import ".."
import "../blocks"
import "../music" as MusicUi

// The media card's cover: the player's art, else the own player's book or
// episode placeholder, else an album glyph on a raised tile. Set `width` and
// `height` (square).
//   player:    MprisPlayer or null
//   ownSpoken: the own player plays a book or an episode
//   radius, dpr
//   ready:     (read) the art is loaded
Rectangle {
    id: root

    property var player: null
    property bool ownSpoken: false
    property real dpr: 1
    readonly property bool ready: cover.status === Image.Ready

    radius: Look.radiusSmall
    color: Theme.surfaceContainerHighest

    MusicUi.MusicCover {
        anchors.fill: parent
        visible: !root.ready && root.ownSpoken
        item: Music.track
        radius: root.radius
        dpr: root.dpr
    }
    Icon {
        anchors.centerIn: parent
        visible: !root.ready && !root.ownSpoken
        name: "album"
        size: Math.min(Look.icon.xl, root.width / 2)
        filled: true
        color: Theme.onSurfaceVariant
    }
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        visible: root.ready

        Image {
            id: cover
            anchors.fill: parent
            asynchronous: true
            cache: true
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(root.width * root.dpr, root.height * root.dpr)
            source: root.player?.trackArtUrl ?? ""
        }
    }
}

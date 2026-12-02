import QtQuick
import "../../../core"
import "../../../modules/media"
import "../../../modules/music"
import ".."
import "../blocks"

// The "cover" look's top (the card draws the bleed): a big
// cover (136 px, 104 when narrow) with a shadow, beside it at the bottom
// the title (24 px; 17 narrow) with the own player's star, artist · album,
// and the synced lyric line in the accent where the player line was (a
// browser: its glyph, name and site; the pill switcher: the pill). The bubbles sit in
// the cover's corner. Always the cover's height. Set `width`.
//   card: the MediaCard (player, own, lyricLine, switcher, ...)
Item {
    id: root

    required property var card

    readonly property bool narrow: width < Look.widgetWideAt
    readonly property int coverSize: narrow ? Look.mediaCoverHeroSmall : Look.mediaCoverHero

    implicitHeight: coverSize

    MediaArt {
        id: art
        objectName: "mediaCover"
        width: root.coverSize
        height: root.coverSize
        radius: Look.radiusNormal
        player: root.card.player
        ownSpoken: root.card.ownSpoken
        dpr: root.card.dpr

        MediaBubbles {
            x: Look.space.sm
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Look.space.sm
            maxWidth: parent.width - 2 * Look.space.sm
            visible: root.card.switcher === "bubbles" && players.length > 1
            players: root.card.players
            player: root.card.player
        }
    }

    MediaTitles {
        anchors.left: art.right
        anchors.leftMargin: Look.space.lg
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        card: root.card
        titleRole: root.narrow ? "headline" : "headlineLarge"
        album: true
    }
}

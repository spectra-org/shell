import QtQuick
import "../../../core"
import "../../../modules/media"
import "../../../modules/music"
import ".."
import "../blocks"
import "../music" as MusicUi

// The "app" look's top (like the music app's now playing): a quiet 104 px
// cover (88 narrow) beside the title, artist and the player line; under it
// the own player's synced lyric line in a tonal strip (its place kept while
// steady). Another player shows its album (else site, else name) there
// without the strip; a book with the chapter seek its book line. The "bubbles" switcher sits in the cover's corner.
// Set `width`.
//   card: the MediaCard
Column {
    id: root

    required property var card

    readonly property bool narrow: width < Look.widgetWideAt
    readonly property int coverSize: narrow ? Look.mediaCoverAppSmall : Look.mediaCoverApp
    readonly property bool lyricShown: card.lyricLine !== ""
    readonly property bool bookShown: card.chapterSeek
    readonly property bool other: card.otherExtras
    readonly property string album: card.player?.trackAlbum ?? ""
    readonly property string site: Media.siteOf(card.player)
    // Another player's line: its album, else its site, else its name; no
    // strip behind it (an empty strip read like an error).
    readonly property string otherText: album !== "" ? album : site !== "" ? site : card.playerName
    readonly property string otherIcon: album !== "" ? "album" : site !== "" ? "public" : "music_note"
    readonly property color otherColor: Theme.onSurfaceVariant

    spacing: Look.spacing

    Item {
        width: parent.width
        height: root.coverSize

        MediaArt {
            id: art
            objectName: "mediaCover"
            width: root.coverSize
            height: root.coverSize
            radius: Look.radiusSmall
            player: root.card.player
            ownSpoken: root.card.ownSpoken
            dpr: root.card.dpr

            MediaBubbles {
                objectName: "mediaBubbles"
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
            anchors.leftMargin: Look.space.md
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            card: root.card
            titleRole: "headline"
            lyric: false
        }
    }

    // The lyric strip: kept while steady (the own player can exist); another
    // player's album there, else a quiet line.
    Rectangle {
        objectName: "mediaStrip"
        width: parent.width
        height: Look.control.md
        visible: root.lyricShown || root.card.keepExtras || root.bookShown
        opacity: root.lyricShown || root.other || root.bookShown ? 1 : 0
        radius: Look.radiusSmall
        color: root.other || root.bookShown ? "transparent" : Look.surfaceColor("high")

        // A book with the chapter seek: how far the whole book is, right
        // over the seek.
        MusicUi.MusicBookLine {
            anchors.bottom: parent.bottom
            width: parent.width
            visible: root.bookShown
        }
        Row {
            visible: !root.bookShown
            x: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 2 * Look.space.md
            spacing: Look.space.sm
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.other ? root.otherIcon : "lyrics"
                size: Look.icon.sm
                color: root.other ? root.otherColor : Theme.primary
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Look.icon.sm - parent.spacing
                role: root.other ? "body" : "bodyStrong"
                color: root.other ? root.otherColor : Theme.primary
                elide: Text.ElideRight
                text: root.other ? root.otherText : root.card.lyricLine
            }
        }
    }
}

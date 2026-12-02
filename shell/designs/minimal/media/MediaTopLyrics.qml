import QtQuick
import "../../../core"
import "../../../modules/media"
import "../../../modules/music"
import ".."
import "../blocks"

// The "lyrics" look's top (the lyric line first): a small header (48 px cover, the
// title and artist, the star), then a block of three lyric lines, the
// previous dim, the current one 24 px in the accent, the next dim. A
// browser, or the own player without synced lyrics, shows its title big in
// the same block (and the artist with the site), so the steady space is
// used. The block has one fixed height. Set `width`.
//   card: the MediaCard
Column {
    id: root

    required property var card

    readonly property bool lyricShown: card.lyricLine !== ""
    readonly property int index: MusicLyrics.index
    readonly property string prevLine: lyricShown ? (MusicLyrics.lines[index - 1]?.text ?? "") : ""
    readonly property string nextLine: lyricShown ? (MusicLyrics.lines[index + 1]?.text ?? "") : ""
    readonly property var player: card.player

    spacing: Look.spacing

    Item {
        width: parent.width
        height: Look.mediaCoverSmall

        MediaArt {
            id: art
            objectName: "mediaCover"
            width: Look.mediaCoverSmall
            height: Look.mediaCoverSmall
            radius: Look.radiusSmall
            player: root.player
            ownSpoken: root.card.ownSpoken
            dpr: root.card.dpr
        }
        MediaTitles {
            anchors.left: art.right
            anchors.leftMargin: Look.space.md
            anchors.right: bubbles.visible ? bubbles.left : parent.right
            anchors.rightMargin: bubbles.visible ? Look.space.sm : 0
            anchors.verticalCenter: parent.verticalCenter
            card: root.card
            lyric: false
            source: root.card.switcher === "pill"
            titleRole: "title"
            titleText: root.lyricShown ? (root.player?.trackTitle || "Unknown title") : root.card.playerName
            // Always two lines, so the header sits alike for every player.
            subText: (root.lyricShown ? (root.player?.trackArtist ?? "") : (Media.siteOf(root.player) || root.player?.trackArtist || "")) || "\u00a0"
        }
        MediaBubbles {
            id: bubbles
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.card.switcher === "bubbles" && players.length > 1
            players: root.card.players
            player: root.player
        }
    }

    Item {
        width: parent.width
        height: Look.mediaLyricBlock
        visible: root.player !== null || root.card.steady

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: Look.space.xs
            visible: root.lyricShown

            Label {
                width: parent.width
                role: "body"
                color: Theme.outline
                elide: Text.ElideRight
                text: root.prevLine
            }
            Label {
                width: parent.width
                role: "headlineLarge"
                color: Theme.primary
                elide: Text.ElideRight
                text: root.card.lyricLine
            }
            Label {
                width: parent.width
                role: "body"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: root.nextLine
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: Look.space.xs
            visible: !root.lyricShown && root.player !== null

            Label {
                width: parent.width
                role: "headlineLarge"
                maximumLineCount: 2
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                text: root.player?.trackTitle || "Unknown title"
            }
            Row {
                width: parent.width
                spacing: Look.space.xs
                MediaGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    player: root.player
                    size: Look.icon.sm
                    color: Theme.outline
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - Look.icon.sm - parent.spacing
                    role: "body"
                    color: Theme.onSurfaceVariant
                    elide: Text.ElideRight
                    text: root.card.sourceLine
                }
            }
        }
    }
}

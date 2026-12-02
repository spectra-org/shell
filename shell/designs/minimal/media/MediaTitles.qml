import QtQuick
import "../../../core"
import "../../../modules/media"
import "../../../modules/music"
import ".."
import "../blocks"

// The title block of the widget looks: the title (with the own player's star
// at its end), artist (· album), then one line: the own player's synced
// lyric in the accent (`lyric`), else the player's glyph, name and site; with
// the pill switcher the player pill instead. Nothing without a player. Set `width`.
//   card:      the MediaCard
//   titleRole: the title's type role
//   album:     album after the artist
//   lyric:     the lyric line may show here ("app" and "lyrics" show it elsewhere)
//   source:    the player line shows ("lyrics"' header has none)
Column {
    id: root

    required property var card
    property string titleRole: "title"
    property bool album: false
    property bool lyric: true
    property bool source: true

    readonly property var player: card.player
    readonly property bool lyricShown: lyric && card.lyricLine !== ""
    property string titleText: player?.trackTitle || "Unknown title"
    property string subText: [player?.trackArtist ?? "", album ? (player?.trackAlbum ?? "") : ""].filter(s => s !== "").join(" · ")

    visible: player !== null
    spacing: Look.space.xs

    Item {
        width: parent.width
        height: title.implicitHeight

        Label {
            id: title
            objectName: "mediaTitle"
            width: parent.width - (star.visible ? star.width + Look.space.sm : 0)
            role: root.titleRole
            elide: Text.ElideRight
            text: root.titleText
        }
        IconButton {
            id: star
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.card.own && !root.card.ownSpoken
            size: "sm"
            kind: "plain"
            icon: "star"
            iconFilled: root.card.ownStarred
            contentColor: root.card.ownStarred ? Theme.yellow : Theme.onSurfaceVariant
            accessibleName: root.card.ownStarred ? "Unstar" : "Star"
            enabled: !Music.hidden
            onClicked: Music.star(Music.track.id, !root.card.ownStarred, "track")
        }
    }
    Label {
        width: parent.width
        visible: text !== ""
        role: "body"
        color: Theme.onSurfaceVariant
        elide: Text.ElideRight
        text: root.subText
    }
    Row {
        width: parent.width
        visible: root.source && root.card.switcher !== "pill" && (root.lyricShown || root.card.playerName !== "")
        spacing: Look.space.xs

        Icon {
            visible: root.lyricShown
            anchors.verticalCenter: parent.verticalCenter
            name: "lyrics"
            size: Look.icon.sm
            color: Theme.primary
        }
        MediaGlyph {
            visible: !root.lyricShown
            anchors.verticalCenter: parent.verticalCenter
            player: root.player
            size: Look.icon.sm
            color: Theme.outline
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - Look.icon.sm - parent.spacing
            role: root.lyricShown ? "bodyStrong" : "caption"
            color: root.lyricShown ? Theme.primary : Theme.outline
            elide: Text.ElideRight
            text: root.lyricShown ? root.card.lyricLine : root.card.sourceLine
        }
    }
    MediaPlayerPill {
        visible: root.card.switcher === "pill"
        player: root.player
        players: root.card.players
        open: root.card.listOpen
        maxWidth: parent.width
        onClicked: root.card.toggleList()
    }
}

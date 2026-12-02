import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../core"
import "../../modules/media"
import "blocks"

// Now playing on the lock. "full": cover, title and artist with
// the controls; "glance": only that something plays, with play/pause (no
// title, no art). Track data is shown only, never sent anywhere.
//   privacy: "full" | "glance"
//   player: an MprisPlayer (default: Media.active); the gallery passes
//           plain objects with the same fields
LockCard {
    id: card

    property string privacy: "full"
    property var player: Media.active
    readonly property bool full: privacy === "full"
    readonly property bool playing: player?.isPlaying ?? false

    icon: "music_note"
    label: full ? (playing ? "Now playing" : "Paused") : "Media"

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.md

        ClippingRectangle {
            visible: card.full && cover.status === Image.Ready
            Layout.preferredWidth: Look.control.lg
            Layout.preferredHeight: Look.control.lg
            radius: Look.radiusSmall
            color: "transparent"

            Image {
                id: cover
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(Look.control.lg * 2, Look.control.lg * 2)
                source: card.full ? (card.player?.trackArtUrl ?? "") : ""
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Label {
                Layout.fillWidth: true
                role: "title"
                elide: Text.ElideRight
                text: card.full ? (card.player?.trackTitle || "Unknown title") : (card.playing ? "Playing" : "Paused")
            }
            Label {
                Layout.fillWidth: true
                visible: card.full && text !== ""
                role: "body"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: card.player?.trackArtist ?? ""
            }
        }

        IconButton {
            visible: card.full
            size: "sm"
            kind: "plain"
            icon: "skip_previous"
            accessibleName: "Previous"
            activeFocusOnTab: false
            enabled: card.player?.canGoPrevious ?? false
            onClicked: card.player?.previous()
        }
        IconButton {
            size: "sm"
            kind: "filled"
            icon: card.playing ? "pause" : "play_arrow"
            accessibleName: card.playing ? "Pause" : "Play"
            activeFocusOnTab: false
            enabled: card.player?.canTogglePlaying ?? false
            onClicked: card.player?.togglePlaying()
        }
        IconButton {
            visible: card.full
            size: "sm"
            kind: "plain"
            icon: "skip_next"
            accessibleName: "Next"
            activeFocusOnTab: false
            enabled: card.player?.canGoNext ?? false
            onClicked: card.player?.next()
        }
    }
}

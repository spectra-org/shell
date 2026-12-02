import QtQuick
import "../../core"
import "../../modules/music"
import "blocks"
import "media"

// The own player's line under the media card's controls: "Up next" and
// the next track; a book with chapters: "Chapter 7 of 24 · 19:36 left"
// (with the chapter seek: "Chapter 7 of 24", or "· Book 42 %") and
// the chapter's name. A click opens the library. Steady: its place is kept
// for every player. Set the width.
//   own:   the shown player is Spectra's; keep: keep the place
//   next:  the next queue entry (or null)
//   other, source: another player shown in the kept place (where it
//          plays, MediaOtherRow), and its name and site
//   opened()
Item {
    id: root

    property bool own: false
    property bool keep: false
    property var next: null
    property var other: null
    property string source: ""
    // The seek covers the chapter (its time left is there); `bookInLine`:
    // no book line elsewhere, so the book's percent goes here.
    property bool chapterSeek: false
    property bool bookInLine: false

    signal opened

    readonly property bool chapter: own && Music.spoken.book && Music.spoken.chapter !== null

    height: Look.control.lg
    visible: keep || (own && (next !== null || chapter))

    MediaOtherRow {
        anchors.fill: parent
        visible: root.other !== null
        player: root.other
        source: root.source
    }

    ListRow {
        anchors.fill: parent
        visible: root.own && (root.next !== null || root.chapter)
        radius: Look.radiusInside(Look.radiusLarge)
        Accessible.name: root.chapter ? "Chapter" : "Up next"
        onClicked: root.opened()

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Look.surfaceColor("high")
            z: -1
        }
        Column {
            x: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 2 * Look.space.md - Look.icon.md - Look.space.sm

            Label {
                role: "caption"
                color: Theme.onSurfaceVariant
                text: root.chapter ? "Chapter " + (Music.spoken.chapterIndex + 1) + " of " + Music.spoken.chapters.length + (!root.chapterSeek ? " · " + Music.fmt(Music.spoken.chapterLeft) + " left" : root.bookInLine ? " · Book " + Math.round(Music.spoken.bookFrac * 100) + " %" : "") : "Up next"
            }
            Label {
                width: parent.width
                role: "body"
                elide: Text.ElideRight
                text: Music.hidden ? "Hidden" : root.chapter ? (Music.spoken.chapter.title || "Chapter " + (Music.spoken.chapterIndex + 1)) : (root.next?.title || "Unknown title")
            }
        }
        Icon {
            anchors.right: parent.right
            anchors.rightMargin: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            name: root.chapter ? "format_list_numbered" : "chevron_right"
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
    }
}

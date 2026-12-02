import QtQuick
import "../../../core"
import "../../../modules/music"
import ".."
import "../blocks"

// The "header" switcher's up next: one text line under the controls,
// "Next", the next title and artist, a queue glyph; a book's chapter line
// instead. A click opens the library. Steady: its place is kept for every
// player. Set `width`.
//   own, keep, next; opened()
//   other, source: another player in the kept place
Item {
    id: root

    property bool own: false
    property bool keep: false
    property var next: null
    property var other: null
    property string source: ""

    signal opened

    readonly property bool chapter: own && Music.spoken.book && Music.spoken.chapter !== null

    implicitHeight: Look.control.sm
    visible: keep || (own && (next !== null || chapter))

    MediaOtherRow {
        anchors.fill: parent
        visible: root.other !== null
        player: root.other
        source: root.source
        line: true
    }

    ListRow {
        anchors.fill: parent
        visible: root.own && (root.next !== null || root.chapter)
        radius: Look.radiusSmall
        Accessible.name: root.chapter ? "Chapter" : "Up next"
        onClicked: root.opened()

        Row {
            x: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 2 * Look.space.sm - Look.icon.md
            spacing: Look.space.sm

            Label {
                id: lead
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                color: Theme.outline
                text: root.chapter ? "Chapter " + (Music.spoken.chapterIndex + 1) + "/" + Music.spoken.chapters.length : "Next"
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - lead.width - parent.spacing
                role: "body"
                elide: Text.ElideRight
                text: Music.hidden ? "Hidden" : root.chapter ? (Music.spoken.chapter.title || "Chapter " + (Music.spoken.chapterIndex + 1)) : [root.next?.title || "Unknown title", root.next?.artist ?? ""].filter(s => s !== "").join(" · ")
            }
        }
        Icon {
            anchors.right: parent.right
            anchors.rightMargin: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            name: root.chapter ? "format_list_numbered" : "queue_music"
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
    }
}

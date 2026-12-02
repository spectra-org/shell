import QtQuick
import "../../core"
import "../../modules/music"

// A book's chapter starts on the media card's seek (the seek covers the
// whole book): a hairline gap in the track at each start
// after the first. Fill the seek's area.
//   length: the book's length (seconds)
Item {
    id: root

    property real length: 0

    visible: Music.spoken.book && length > 0

    Repeater {
        model: root.visible ? Music.spoken.chapters.slice(1) : []

        Rectangle {
            required property var modelData
            x: Math.round(root.width * modelData.start / root.length)
            anchors.verticalCenter: parent.verticalCenter
            width: Look.stroke.ring
            height: Look.mediaTrack
            color: Look.surfaceColor("normal")
        }
    }
}

import QtQuick
import "../../../core"
import "../blocks"
import ".."

// The share picker sheet's head (123, SP1): a glyph in a primaryContainer
// disc, "Share your screen", what to do (or, in its last seconds, that it
// is about to cancel), Esc.
//   remaining: seconds before it cancels (-1 = not yet)
Row {
    id: root

    property int remaining: -1

    spacing: Look.space.md

    Rectangle {
        width: Look.control.md
        height: Look.control.md
        radius: Look.radiusFull
        color: root.remaining >= 0 ? Theme.errorContainer : Theme.primaryContainer
        anchors.verticalCenter: parent.verticalCenter

        Icon {
            anchors.centerIn: parent
            name: root.remaining >= 0 ? "timer" : "screen_share"
            filled: true
            color: root.remaining >= 0 ? Theme.onErrorContainer : Theme.primary
        }
    }

    Column {
        width: root.width - Look.control.md - esc.width - 2 * Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        Label {
            role: "headline"
            text: "Share your screen"
        }
        Label {
            role: "bodySmall"
            color: root.remaining >= 0 ? Theme.error : Theme.onSurfaceVariant
            text: root.remaining >= 0 ? "Still there? Cancels in " + root.remaining + " s." : "Choose what the app will see"
        }
    }

    KeyHint {
        id: esc
        anchors.verticalCenter: parent.verticalCenter
        key: "Esc"
    }
}

import QtQuick
import ".."
import "../../../core"
import "../blocks"

// The history's empty state: a glyph in a disc, one line, one hint.
// Server off: cloud_off, "Notification server off".
//   serving, dnd
Item {
    id: root

    property bool serving: true
    property bool dnd: false

    Column {
        anchors.centerIn: parent
        width: parent.width
        spacing: Look.space.sm

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: HistorySizes.emptyDisc
            height: HistorySizes.emptyDisc
            radius: Look.radiusFull
            color: Look.surfaceColor("high")

            Icon {
                anchors.centerIn: parent
                name: !root.serving ? "cloud_off" : "notifications_off"
                size: Look.icon.xl
                color: Theme.primary
            }
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "title"
            text: root.serving ? "All caught up" : "Notification server off"
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            wrapMode: Text.Wrap
            text: !root.serving ? "Another notification server owns the name, or [notifications] enable is false." : root.dnd ? "Popups are paused; critical ones still show." : "New notifications land here."
        }
    }
}

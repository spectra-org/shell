import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// Do not disturb as a switch row (caelestia look): a pill with the
// glyph, "Do not disturb" and a switch; on, the row turns tonal and the
// glyph yellow. A click anywhere on it toggles.
//   dnd: on
Item {
    id: root

    property bool dnd: false

    implicitHeight: Look.control.md

    Rectangle {
        anchors.fill: parent
        radius: Look.radiusFull
        color: root.dnd ? Theme.primaryContainer : Theme.surface
        Behavior on color {
            SmallColorAnim {}
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifications.toggleDnd()
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Look.space.md
        anchors.rightMargin: Look.space.sm
        spacing: Look.space.sm

        Icon {
            name: "do_not_disturb_on"
            filled: root.dnd
            size: Look.icon.md
            color: root.dnd ? Theme.yellow : Theme.onSurfaceVariant
        }
        Label {
            Layout.fillWidth: true
            role: "bodyStrong"
            color: root.dnd ? Theme.onPrimaryContainer : Theme.onSurface
            text: "Do not disturb"
        }
        Switch {
            checked: root.dnd
            accessibleName: "Do not disturb"
            onToggled: Notifications.toggleDnd()
        }
    }
}

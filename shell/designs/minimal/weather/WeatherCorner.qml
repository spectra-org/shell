import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The top-right corner of the weather widget: the report's time, or
// while stale a small error chip with its age instead (the card keeps its
// height).
//   current, stale
Item {
    id: root

    property var current: null
    property bool stale: false

    implicitWidth: stale ? chip.width : time.implicitWidth
    implicitHeight: Look.icon.md

    Label {
        id: time
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.stale
        role: "caption"
        tabular: true
        color: Theme.outline
        text: WeatherFormat.updatedAt(root.current)
    }
    Rectangle {
        id: chip
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.stale
        width: chipRow.implicitWidth + 2 * Look.space.sm
        height: Look.icon.md + Look.space.xs
        radius: Look.radiusFull
        color: Theme.errorContainer

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: Look.space.xs
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "sync_problem"
                size: Look.icon.sm
                color: Theme.onErrorContainer
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                color: Theme.onErrorContainer
                text: WeatherFormat.ageOf(root.current)
            }
        }
    }
}

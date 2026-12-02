import QtQuick
import "../../../core"
import "../blocks"
import ".."

// SR1's pill at the foot of the screen with the keyboard (123): what to
// do, the keys, Share region.
//   canShare; shared(), back()
Item {
    id: root

    property bool canShare: false

    signal shared
    signal back

    implicitWidth: row.implicitWidth + Look.space.lg + Look.space.sm
    implicitHeight: Look.control.md + 2 * Look.space.sm

    Surface {
        anchors.fill: parent
        level: "normal"
        radius: Look.radiusFull
        floating: true
    }

    Row {
        id: row
        x: Look.space.lg
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.md

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "crop_free"
            color: Theme.primary
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "body"
            text: "Drag a region, click a window to snap"
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Look.stroke.hairline
            height: Look.icon.lg
            color: Theme.outlineVariant
        }
        KeyHint {
            anchors.verticalCenter: parent.verticalCenter
            key: "↵"
            text: "share"
        }
        KeyHint {
            anchors.verticalCenter: parent.verticalCenter
            key: "Esc"
            text: "back"
        }
        Button {
            size: "sm"
            text: "Share region"
            enabled: root.canShare
            onClicked: root.shared()
        }
    }
}

import QtQuick
import "../../../core"
import "../blocks"
import ".."

// A key's name in a hairline box, optionally followed by what it does
// (the share picker's footer hints, 123).
//   key, text ("" = the key alone), ink
Row {
    id: root

    property string key: ""
    property string text: ""
    property color ink: Theme.onSurfaceVariant

    spacing: Look.space.sm - Look.space.xs / 2

    Rectangle {
        width: keyLabel.implicitWidth + 2 * Look.space.sm - Look.space.xs / 2
        height: keyLabel.implicitHeight + Look.space.xs
        radius: Look.space.sm - Look.space.xs / 2
        color: "transparent"
        border.width: Look.stroke.hairline
        border.color: Qt.alpha(root.ink, 0.45)
        anchors.verticalCenter: parent.verticalCenter

        Label {
            id: keyLabel
            anchors.centerIn: parent
            role: "caption"
            font.weight: Font.Medium
            color: root.ink
            text: root.key
        }
    }

    Label {
        visible: root.text !== ""
        anchors.verticalCenter: parent.verticalCenter
        role: "bodySmall"
        color: Theme.outline
        text: root.text
    }
}

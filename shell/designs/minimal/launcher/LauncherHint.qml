import QtQuick
import ".."
import "../../../core"
import "../blocks"

// The apps search's hint (185 PX3): commands match too.
Row {
    id: root

    property string text: ""

    spacing: Look.space.sm
    Icon {
        anchors.verticalCenter: parent.verticalCenter
        name: "keyboard_command_key"
        size: Look.icon.sm
        color: Theme.outline
    }
    Label {
        anchors.verticalCenter: parent.verticalCenter
        role: "bodySmall"
        color: Theme.outline
        text: root.text
    }
}

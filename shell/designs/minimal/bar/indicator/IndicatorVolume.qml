import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// The volume look: the level glyph over the label.
//   indicator: the BarIndicator it draws
Column {
    id: root

    required property var indicator

    spacing: 0

    Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        name: root.indicator.it.levelIcon || root.indicator.it.icon
        size: Look.barIconSize
        filled: Look.barIconFilled
        color: root.indicator.urgent ? Theme.error : Look.barStatusColor
    }
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        role: "caption"
        tabular: true
        color: Look.barIconColor
        text: root.indicator.it.label
    }
}

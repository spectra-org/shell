import QtQuick
import "../../../core"
import ".."
import "../blocks"

// One of the popout's five round actions (PP1): a tonal round button and
// its label under it; off (faded, no click) while it cannot work.
//   icon, text: glyph and label
//   on:         it works now
//   clicked()
Column {
    id: root

    property string icon: ""
    property string text: ""
    property bool on: true

    signal clicked

    spacing: Look.space.xs
    opacity: on ? 1 : Look.stateLayer.disabled

    IconButton {
        anchors.horizontalCenter: parent.horizontalCenter
        icon: root.icon
        iconSize: Look.icon.md
        iconFilled: true
        kind: "tonal"
        enabled: root.on
        accessibleName: root.text
        onClicked: root.clicked()
    }
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        role: "caption"
        color: Theme.onSurfaceVariant
        text: root.text
    }
}

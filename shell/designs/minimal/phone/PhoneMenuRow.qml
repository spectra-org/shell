import QtQuick
import QtQuick.Layouts
import "../../../core"
import ".."
import "../blocks"

// A menu row of the popout (PP1's commands): control.sm, a glyph and a
// name; off (faded, no click) while the phone is away.
//   icon, text: glyph and name
//   on:         it works now
//   clicked()
ListRow {
    id: root

    property string icon: ""
    property string text: ""
    property bool on: true

    implicitHeight: Look.control.sm
    radius: Look.radiusFull
    enabled: on
    opacity: on ? 1 : Look.stateLayer.disabled
    Accessible.name: text

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Look.space.md
        anchors.rightMargin: Look.space.md
        spacing: Look.space.md

        Icon {
            name: root.icon
            size: Look.icon.md
            filled: true
            color: Theme.onSurfaceVariant
        }
        Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.text
        }
    }
}

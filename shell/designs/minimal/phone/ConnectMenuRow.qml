import QtQuick
import QtQuick.Layouts
import "../../../core"
import ".."
import "../blocks"
import "../sharepicker"

// A menu row of the connect menu (175: Open Connect, Pair a new device…,
// "n more"): control.sm, a glyph, a name and its key; off (faded, no click)
// while it cannot work.
//   icon, text: glyph and name
//   hint:       its key ("" none)
//   on:         it works now
//   clicked()
ListRow {
    id: root

    property string icon: ""
    property string text: ""
    property string hint: ""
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
        KeyHint {
            visible: root.hint !== ""
            key: root.hint
        }
    }
}

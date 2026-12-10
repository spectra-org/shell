import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A small count or mark on a glyph's corner.
//   text: what it says ("2", "!"); glyph: a glyph instead ("pause")
//   tone: its fill
Rectangle {
    id: root

    property string text: ""
    property string glyph: ""
    property color tone: Theme.primary

    implicitHeight: Look.icon.sm
    implicitWidth: Math.max(implicitHeight, label.implicitWidth + Look.space.xs * 2)
    radius: height / 2
    color: tone

    Label {
        id: label
        visible: root.glyph === ""
        anchors.centerIn: parent
        role: "caption"
        tabular: true
        text: root.text
        color: Theme.surface
    }
    Icon {
        visible: root.glyph !== ""
        anchors.centerIn: parent
        name: root.glyph
        filled: true
        size: Look.icon.sm - Look.space.xs
        color: Theme.surface
    }
}

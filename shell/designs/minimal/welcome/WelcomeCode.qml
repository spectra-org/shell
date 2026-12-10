import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A line to copy (Lua, Nix, a command), mono, on a low surface; never run.
//   text
Rectangle {
    id: root

    property string text: ""

    width: parent?.width ?? 0
    implicitHeight: code.implicitHeight + 2 * Look.space.sm
    radius: Look.radiusSmall
    color: Look.surfaceColor("low")

    Label {
        id: code
        anchors.fill: parent
        anchors.margins: Look.space.sm
        anchors.leftMargin: Look.space.md
        role: "bodySmall"
        font.family: "monospace"
        color: Theme.onSurface
        text: root.text
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
    }
}

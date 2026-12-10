import QtQuick
import "../../../core"
import ".."
import "../blocks"

// One line of a step: a round glyph, a bold title and a supporting line,
// something at the end (a chip, a button) as children.
//   icon, title, sub; tone: "" | "ok" | "warn" | "fail" (the glyph's tint)
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string sub: ""
    property string tone: ""
    default property alias trailing: end.data

    readonly property color _tint: tone === "ok" ? Theme.primary : tone === "warn" ? Theme.tertiary : tone === "fail" ? Theme.error : Theme.onSurfaceVariant

    implicitHeight: Math.max(Look.control.lg, text.implicitHeight)
    width: parent?.width ?? 0

    Rectangle {
        id: glyph
        anchors.verticalCenter: parent.verticalCenter
        width: Look.control.md
        height: width
        radius: width / 2
        color: Look.surfaceColor("high")

        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: Look.icon.md
            color: root._tint
        }
    }

    Column {
        id: text
        anchors.left: glyph.right
        anchors.leftMargin: Look.space.md
        anchors.right: end.left
        anchors.rightMargin: Look.space.md
        anchors.verticalCenter: parent.verticalCenter

        Label {
            width: parent.width
            role: "bodyStrong"
            text: root.title
            elide: Text.ElideRight
        }
        Label {
            width: parent.width
            visible: root.sub !== ""
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            text: root.sub
            wrapMode: Text.Wrap
        }
    }

    Row {
        id: end
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.sm
    }
}

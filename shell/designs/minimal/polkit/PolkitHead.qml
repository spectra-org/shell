import QtQuick
import "../../../core"
import "../blocks"
import ".."

// The question: the shield tile, "Authentication required", polkit's
// message (hidden while sharing) and the action id, always.
//   message, actionId, hidden
Item {
    id: root

    property string message: ""
    property string actionId: ""
    property bool hidden: false

    width: parent?.width ?? 0
    height: Math.max(PolkitLook.tile, words.height)

    Rectangle {
        id: tile
        width: PolkitLook.tile
        height: width
        radius: Look.radiusNormal
        color: Theme.primaryContainer

        Icon {
            anchors.centerIn: parent
            name: "shield_lock"
            size: Look.icon.xl - Look.space.xs
            filled: true
            color: Theme.primary
        }
    }
    Column {
        id: words
        anchors.left: tile.right
        anchors.leftMargin: Look.space.lg
        anchors.right: parent.right
        spacing: Look.space.xs

        Label {
            width: parent.width
            role: "headline"
            wrapMode: Text.Wrap
            text: "Authentication required"
        }
        Label {
            width: parent.width
            role: "body"
            color: root.hidden ? Theme.outline : Theme.onSurfaceVariant
            font.italic: root.hidden
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            text: root.hidden ? "Hidden while the screen is shared" : root.message
        }
        Label {
            width: parent.width
            role: "caption"
            color: Theme.outline
            font.family: PolkitLook.mono
            wrapMode: Text.WrapAnywhere
            text: root.actionId
        }
    }
}
